package lu.ios.biokinetics.editor

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import java.util.Optional
import lu.ios.biokinetics.R
import lu.ios.biokinetics.shared.Compartment
import lu.ios.biokinetics.shared.EditorAction
import lu.ios.biokinetics.shared.Transfer
import lu.ios.biokinetics.ui.AppIcon
import lu.ios.biokinetics.ui.Tint
import lu.ios.biokinetics.ui.orNull
import lu.ios.vitral.GlassList
import lu.ios.vitral.VitralTheme
import lu.ios.vitral.glassSection

/** The document's settings, and what the model is made of: two pages. */
@Composable
internal fun ModelPanel(store: EditorStore) {
    val page by store.select { it.modelPage }
    PanelPages(
        listOf(
            PanelPage("document", stringResource(R.string.common_document), R.drawable.ic_description),
            PanelPage("contents", stringResource(R.string.common_model), R.drawable.ic_list),
        ),
        page,
        { store.dispatch(EditorAction.showModelPage(it)) },
    ) { if (it == "document") DocumentPage(store) else ContentsPage(store) }
}

private sealed interface ContentsRow {
    val key: String

    data class OfCompartment(val compartment: Compartment) : ContentsRow {
        override val key = "compartment ${compartment.id}"
    }

    data class OfTransfer(val transfer: Transfer) : ContentsRow {
        override val key = "transfer ${transfer.index}"
    }

    data class Add(override val key: String) : ContentsRow
}

private class ContentsSection(val title: String?, val note: String?, val rows: List<ContentsRow>) {
    /** Its header, when it has one, its rows and the gap under them. */
    val itemCount get() = rows.size + 1 + firstRow
    val firstRow get() = if (title == null) 0 else 1
}

private val AddCompartment = ContentsRow.Add("add compartment")
private val AddTransfer = ContentsRow.Add("add transfer")

/** Every compartment, under its substance when there are several, and every transfer. What's picked on the canvas is scrolled to. */
@Composable
private fun ContentsPage(store: EditorStore) {
    val nuclides by store.select { it.nuclides.asList() }
    val compartments by store.select { it.compartments.asList() }
    val transfers by store.select { it.transfers.asList() }
    val pickedCompartment by store.select { it.selectedCompartment.orNull()?.id }
    val pickedTransfer by store.select { it.selectedTransfer.orNull()?.index }
    val compartmentsTitle = stringResource(R.string.common_compartments)
    val transfersTitle = stringResource(R.string.common_transfers)

    val rows = compartments.map { ContentsRow.OfCompartment(it) }
    val made = if (nuclides.size > 1) {
        nuclides.map { nuclide -> ContentsSection(nuclide.name, nuclide.halfLifeShortText.orNull(), rows.filter { it.compartment.nuclide == nuclide.id }) } +
            ContentsSection(null, null, listOf(AddCompartment))
    } else {
        listOf(ContentsSection(compartmentsTitle, null, rows + AddCompartment))
    }
    val sections = made + ContentsSection(transfersTitle, null, transfers.map { ContentsRow.OfTransfer(it) } + AddTransfer)

    val list = rememberLazyListState()
    val picked = pickedCompartment?.let { "compartment $it" } ?: pickedTransfer?.let { "transfer $it" }
    LaunchedEffect(picked) {
        val section = sections.indexOfFirst { part -> part.rows.any { it.key == picked } }
        if (section < 0) return@LaunchedEffect
        val item = sections.take(section).sumOf { it.itemCount } + sections[section].firstRow + sections[section].rows.indexOfFirst { it.key == picked }
        list.animateScrollToItem(item, -list.layoutInfo.viewportSize.height / 2)
    }
    GlassList(Modifier.fillMaxSize(), list) {
        sections.forEach { section ->
            glassSection(
                section.rows,
                { it.key },
                section.title,
                section.note?.let { note -> { Text(note) } },
            ) { row ->
                when (row) {
                    is ContentsRow.OfCompartment -> CompartmentRow(store, row.compartment, row.compartment.id == pickedCompartment)
                    is ContentsRow.OfTransfer -> TransferRow(store, row.transfer, row.transfer.index == pickedTransfer)
                    AddCompartment -> AddRow(stringResource(R.string.editor_add_compartment)) { store.dispatch(EditorAction.addCompartment()) }
                    else -> AddRow(stringResource(R.string.editor_add_transfer)) { store.dispatch(EditorAction.beginTransfer(Optional.empty(), Optional.empty())) }
                }
            }
        }
    }
}

@Composable
private fun AddRow(text: String, onClick: () -> Unit) = Row(
    Modifier.fillMaxWidth().clickable(role = Role.Button, onClick = onClick).heightIn(min = 48.dp).padding(horizontal = 16.dp),
    Arrangement.spacedBy(8.dp),
    Alignment.CenterVertically,
) {
    AppIcon(R.drawable.ic_add_circle, null, tint = VitralTheme.accent.base)
    Text(text, color = VitralTheme.accent.base, style = VitralTheme.typography.bodyStrong)
}

/** A row that is picked by a tap, and then offers to edit and delete what it stands for. */
@Composable
private fun PickedRow(isPicked: Boolean, onClick: () -> Unit, content: @Composable RowScope.() -> Unit) = Row(
    Modifier.fillMaxWidth().background(if (isPicked) VitralTheme.accent.base.copy(alpha = 0.14f) else Color.Transparent)
        .selectable(isPicked, role = Role.Button, onClick = onClick).heightIn(min = 48.dp).padding(start = 16.dp, end = if (isPicked) 4.dp else 16.dp),
    Arrangement.spacedBy(10.dp),
    Alignment.CenterVertically,
) { content() }

@Composable
private fun RowActions(onEdit: () -> Unit, onDelete: () -> Unit) = Row {
    RowButton(R.drawable.ic_edit, stringResource(R.string.common_edit), VitralTheme.accent.base, onEdit)
    RowButton(R.drawable.ic_delete, stringResource(R.string.common_delete), VitralTheme.colors.danger, onDelete)
}

@Composable
private fun CompartmentRow(store: EditorStore, compartment: Compartment, isPicked: Boolean) {
    val elimination by store.select { it.eliminationLabel }
    val intake by store.select { it.intakeLabel }
    val id = compartment.id
    PickedRow(isPicked, { store.dispatch(EditorAction.selectCompartment(if (isPicked) Optional.empty() else Optional.of(id))) }) {
        TintDot(compartment.hue, 18.dp)
        Column(Modifier.weight(1f).padding(vertical = 4.dp), Arrangement.spacedBy(1.dp)) {
            Text(
                compartment.name,
                style = VitralTheme.typography.detail,
                fontWeight = if (isPicked) FontWeight.SemiBold else FontWeight.Normal,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
            if (compartment.isTracked || compartment.isDisposed || compartment.isIntake) {
                Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                    if (compartment.isTracked) Flag(stringResource(R.string.editor_track))
                    if (compartment.isDisposed) Flag(elimination)
                    if (compartment.isIntake) Flag(intake)
                }
            }
        }
        if (isPicked) RowActions({ store.dispatch(EditorAction.editCompartment(id)) }) { store.dispatch(EditorAction.deleteCompartment(id)) }
    }
}

@Composable
private fun Flag(text: String) = Text(
    text,
    Modifier.background(VitralTheme.colors.ink.copy(alpha = 0.12f), CircleShape).padding(horizontal = 6.dp, vertical = 1.dp),
    color = VitralTheme.colors.inkMuted,
    style = VitralTheme.typography.captionSmall,
    maxLines = 1,
)

@Composable
private fun TransferRow(store: EditorStore, transfer: Transfer, isPicked: Boolean) {
    PickedRow(isPicked, { store.dispatch(EditorAction.selectTransfer(if (isPicked) Optional.empty() else Optional.of(transfer))) }) {
        AppIcon(R.drawable.ic_arrow_forward, null, size = 14.dp, tint = VitralTheme.colors.inkMuted)
        Text(transfer.name, color = Tint.indicator(transfer.fromHue, VitralTheme.colors.isDark), style = VitralTheme.typography.codeSmall, fontWeight = FontWeight.SemiBold)
        Text("${transfer.fromName} → ${transfer.toName}", Modifier.weight(1f), style = VitralTheme.typography.detail, maxLines = 1, overflow = TextOverflow.Ellipsis)
        if (isPicked) {
            RowActions({ store.dispatch(EditorAction.editTransfer(transfer.index)) }) { store.dispatch(EditorAction.deleteTransfer(transfer.index)) }
        } else {
            Text(transfer.rateText, color = VitralTheme.colors.inkFaint, style = VitralTheme.typography.codeSmall)
        }
    }
}

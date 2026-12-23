package lu.ios.biokinetics.editor

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import java.util.Optional
import lu.ios.biokinetics.R
import lu.ios.biokinetics.shared.Compartment
import lu.ios.biokinetics.shared.EditorAction
import lu.ios.biokinetics.shared.Transfer
import lu.ios.biokinetics.shared.TransferDraft
import lu.ios.biokinetics.ui.AppIcon
import lu.ios.biokinetics.ui.Tint
import lu.ios.biokinetics.ui.orNull
import lu.ios.vitral.EmptyState
import lu.ios.vitral.GlassPanel
import lu.ios.vitral.GlassTextField
import lu.ios.vitral.Hairline
import lu.ios.vitral.MenuField
import lu.ios.vitral.RadioGroup
import lu.ios.vitral.SectionLabel
import lu.ios.vitral.SwitchRow
import lu.ios.vitral.VitralTheme

/** Everything about what is picked: a compartment, a transfer, or a transfer being made. */
@Composable
internal fun Inspector(store: EditorStore) {
    val draft by store.select { it.transferDraft.orNull() }
    val compartment by store.select { it.selectedCompartment.orNull() }
    val transfer by store.select { it.selectedTransfer.orNull() }
    val new = draft
    val pickedCompartment = compartment
    val pickedTransfer = transfer
    when {
        new != null -> Headed { ScrollingPage { NewTransfer(store, new) } }
        pickedCompartment != null -> Pages(store) { page ->
            Head(pickedCompartment.name, stringResource(R.string.common_compartment)) { TintDot(pickedCompartment.hue, 34.dp) }
            if (page == "details") CompartmentDetails(store, pickedCompartment) else CompartmentRelationships(store, pickedCompartment)
        }
        pickedTransfer != null -> Pages(store) { page ->
            Head(pickedTransfer.name, "${pickedTransfer.fromName} → ${pickedTransfer.toName}") { BranchIcon() }
            if (page == "details") TransferDetails(store, pickedTransfer) else TransferRelationships(store, pickedTransfer)
        }
        else -> Headed {
            Box(Modifier.fillMaxSize().padding(24.dp), Alignment.Center) {
                EmptyState(
                    stringResource(R.string.editor_nothing_selected),
                    message = stringResource(R.string.editor_pick_something_to_edit),
                    artwork = { AppIcon(R.drawable.ic_touch_app, null, size = 48.dp) },
                )
            }
        }
    }
}

@Composable
private fun Pages(store: EditorStore, content: @Composable (String) -> Unit) {
    val page by store.select { it.inspectorPage }
    PanelPages(
        listOf(
            PanelPage("details", stringResource(R.string.editor_details), R.drawable.ic_tune),
            PanelPage("relationships", stringResource(R.string.editor_relationships), R.drawable.ic_fork_right),
        ),
        page,
        { store.dispatch(EditorAction.showInspectorPage(it)) },
    ) { ScrollingPage { content(it) } }
}

/** Under the panel's own heading, for what has no pages. */
@Composable
private fun Headed(content: @Composable () -> Unit) = Column(Modifier.fillMaxSize()) {
    SectionLabel(stringResource(R.string.editor_inspector_heading), Modifier.padding(start = 12.dp, top = 16.dp, bottom = 10.dp))
    Hairline()
    content()
}

@Composable
private fun BranchIcon() = AppIcon(R.drawable.ic_fork_right, null, size = 26.dp, tint = VitralTheme.colors.inkMuted)

/** What the page is about. */
@Composable
private fun Head(title: String, subtitle: String, icon: @Composable () -> Unit) = Row(Modifier.padding(bottom = 16.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
    icon()
    Column {
        Text(title, style = VitralTheme.typography.title)
        Text(subtitle, color = VitralTheme.colors.inkFaint, style = VitralTheme.typography.detail)
    }
}

private val Card = RoundedCornerShape(16.dp)

// A new transfer

/** Its two ends, chosen from the model's compartments; made once both are chosen and differ. */
@Composable
private fun NewTransfer(store: EditorStore, draft: TransferDraft) {
    val compartments by store.select { it.compartments.asList() }
    val none = stringResource(R.string.common_none)
    val names = compartments.associate { it.id to it.name }
    val ends = listOf<String?>(null) + compartments.map { it.id }
    Head(stringResource(R.string.editor_new_transfer), stringResource(R.string.common_transfers)) { BranchIcon() }
    GlassPanel(Modifier.padding(bottom = 18.dp), shape = Card, contentPadding = PaddingValues(horizontal = 15.dp)) {
        MenuField(ends, draft.from.orNull(), { store.dispatch(EditorAction.setTransferFrom(Optional.ofNullable(it))) }, optionText = { names[it] ?: none }) {
            Text(stringResource(R.string.editor_from))
        }
        Hairline()
        MenuField(ends, draft.to.orNull(), { store.dispatch(EditorAction.setTransferTo(Optional.ofNullable(it))) }, optionText = { names[it] ?: none }) {
            Text(stringResource(R.string.editor_to))
        }
    }
    Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween, Alignment.CenterVertically) {
        Text(
            stringResource(R.string.common_cancel),
            Modifier.clip(CircleShape).clickable(role = Role.Button) { store.dispatch(EditorAction.cancelTransfer()) }.padding(horizontal = 8.dp, vertical = 12.dp),
            color = VitralTheme.colors.inkMuted,
            style = VitralTheme.typography.body,
        )
        TextAction(
            stringResource(R.string.editor_add_transfer),
            { store.dispatch(EditorAction.createTransfer()) },
            color = if (draft.isComplete) VitralTheme.accent.base else VitralTheme.colors.inkFaint,
            enabled = draft.isComplete,
        )
    }
}

// A compartment

@Composable
private fun CompartmentDetails(store: EditorStore, compartment: Compartment) {
    val id = compartment.id
    Part(stringResource(R.string.common_name)) {
        GlassTextField(compartment.name, { store.dispatch(EditorAction.renameCompartment(id, it)) }, stringResource(R.string.common_name), Modifier.fillMaxWidth())
    }
    Part(stringResource(R.string.editor_color)) { Palette(compartment.tint.toInt()) { store.dispatch(EditorAction.setTint(id, it.toLong())) } }
    Part(stringResource(R.string.editor_flags)) { Flags(store, compartment) }
    CompartmentSubstance(store, compartment)
}

/** The compartment colours, in one row. */
@Composable
private fun Palette(selected: Int, onSelect: (Int) -> Unit) {
    val isDark = VitralTheme.colors.isDark
    val name = stringResource(R.string.editor_color)
    Row(Modifier.fillMaxWidth().selectableGroup(), Arrangement.SpaceBetween) {
        Compartment.paletteHues().forEachIndexed { index, hue ->
            val isSelected = index == selected
            // The whole slot takes the tap; the dot is what's seen of it.
            Box(
                Modifier.weight(1f).heightIn(min = 44.dp).selectable(isSelected, role = Role.RadioButton) { onSelect(index) }.semantics { contentDescription = "$name ${index + 1}" },
                Alignment.Center,
            ) {
                Spacer(
                    Modifier.padding(3.dp).widthIn(max = 32.dp).fillMaxWidth().aspectRatio(1f).background(Tint.background(hue, isDark), CircleShape)
                        .border(if (isSelected) 2.5.dp else 0.5.dp, if (isSelected) Tint.indicator(hue, isDark) else Tint.border(hue, isDark), CircleShape),
                )
            }
        }
    }
}

@Composable
private fun Flags(store: EditorStore, compartment: Compartment) = GlassPanel(shape = Card, contentPadding = PaddingValues()) {
    val elimination by store.select { it.eliminationLabel }
    val intake by store.select { it.intakeLabel }
    val fraction = stringResource(R.string.editor_fraction)
    val colors = VitralTheme.colors
    val id = compartment.id
    FlagSwitch(stringResource(R.string.editor_track), VitralTheme.accent.base, compartment.isTracked) { store.dispatch(EditorAction.setTracked(id, it)) }
    Hairline()
    FlagSwitch(elimination, colors.warning, compartment.isDisposed) { store.dispatch(EditorAction.setDisposed(id, it)) }
    Hairline()
    FlagSwitch(intake, colors.success, compartment.isIntake) { store.dispatch(EditorAction.setIntake(id, it)) }
    if (compartment.isIntake) {
        Hairline()
        Row(Modifier.padding(horizontal = 15.dp, vertical = 10.dp), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
            FlagDot(colors.success.copy(alpha = 0.4f))
            Text(fraction, style = VitralTheme.typography.body)
            NumberField(fraction, compartment.fractionInput, { store.dispatch(EditorAction.typeFraction(id, it)) }, { store.dispatch(EditorAction.endNumber()) }, Modifier.weight(1f))
        }
    }
}

@Composable
private fun FlagSwitch(label: String, color: Color, isOn: Boolean, onChange: (Boolean) -> Unit) = SwitchRow(isOn, onChange, Modifier.padding(horizontal = 15.dp)) {
    Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
        FlagDot(color)
        Text(label)
    }
}

@Composable
private fun FlagDot(color: Color) = Spacer(Modifier.size(9.dp).background(color, CircleShape))

/** What the compartment holds: a choice only when the model has several. */
@Composable
private fun CompartmentSubstance(store: EditorStore, compartment: Compartment) {
    val nuclides by store.select { it.nuclides.asList() }
    val title by store.select { it.substanceLabel }
    val current = nuclides.firstOrNull { it.id == compartment.nuclide }
    SectionLabel(title, Modifier.padding(bottom = 4.dp))
    if (nuclides.size > 1) {
        RadioGroup(
            nuclides,
            current,
            { store.dispatch(EditorAction.setNuclide(compartment.id, it.id)) },
            detail = { nuclide -> nuclide.halfLifeText.orNull()?.let { Text(it) } },
        ) { Text(it.name) }
    } else if (current != null) {
        GlassPanel(shape = RoundedCornerShape(12.dp), contentPadding = PaddingValues(horizontal = 14.dp, vertical = 12.dp)) {
            Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween, Alignment.CenterVertically) {
                Text(current.name, style = VitralTheme.typography.body)
                current.halfLifeText.orNull()?.let { Text(it, color = VitralTheme.colors.inkMuted, style = VitralTheme.typography.codeSmall) }
            }
        }
    }
}

@Composable
private fun CompartmentRelationships(store: EditorStore, compartment: Compartment) {
    val transfers by store.select { it.transfers.asList() }
    TransferGroup(store, stringResource(R.string.editor_outbound), transfers.filter { it.from == compartment.id }, isOutbound = true)
    TransferGroup(store, stringResource(R.string.editor_inbound), transfers.filter { it.to == compartment.id }, isOutbound = false)
    TextAction(stringResource(R.string.editor_add_transfer), { store.dispatch(EditorAction.beginTransfer(Optional.of(compartment.id), Optional.empty())) })
}

@Composable
private fun TransferGroup(store: EditorStore, title: String, transfers: List<Transfer>, isOutbound: Boolean) {
    if (transfers.isEmpty()) return
    Part(title) {
        Rows(transfers) { transfer ->
            Row(
                Modifier.fillMaxWidth().clickable(role = Role.Button) { store.dispatch(EditorAction.editTransfer(transfer.index)) }.heightIn(min = 44.dp).padding(horizontal = 15.dp),
                Arrangement.spacedBy(10.dp),
                Alignment.CenterVertically,
            ) {
                Text(
                    transfer.name,
                    Modifier.widthIn(min = 28.dp),
                    color = Tint.indicator(transfer.fromHue, VitralTheme.colors.isDark),
                    style = VitralTheme.typography.codeSmall,
                    fontWeight = FontWeight.SemiBold,
                )
                AppIcon(if (isOutbound) R.drawable.ic_arrow_forward else R.drawable.ic_arrow_back, null, size = 14.dp, tint = VitralTheme.colors.inkMuted)
                TintDot(if (isOutbound) transfer.toHue else transfer.fromHue, 12.dp)
                Text(if (isOutbound) transfer.toName else transfer.fromName, Modifier.weight(1f), style = VitralTheme.typography.detail, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text(transfer.rateText, color = VitralTheme.colors.inkFaint, style = VitralTheme.typography.codeSmall)
            }
        }
    }
}

// A transfer

@Composable
private fun TransferDetails(store: EditorStore, transfer: Transfer) {
    val unit by store.select { it.rateUnit }
    val rate = stringResource(R.string.editor_rate)
    Part(stringResource(R.string.editor_rate_with_unit, unit)) {
        NumberField(
            rate,
            transfer.rateInput,
            { store.dispatch(EditorAction.typeRate(transfer.index, it)) },
            { store.dispatch(EditorAction.endNumber()) },
            Modifier.fillMaxWidth(),
            isMonospaced = true,
        )
    }
    Part(stringResource(R.string.editor_endpoints)) {
        GlassPanel(shape = Card, contentPadding = PaddingValues()) {
            Endpoint(stringResource(R.string.editor_from), transfer.fromName, transfer.fromHue) { store.dispatch(EditorAction.editCompartment(transfer.from)) }
            Hairline()
            Endpoint(stringResource(R.string.editor_to), transfer.toName, transfer.toHue) { store.dispatch(EditorAction.editCompartment(transfer.to)) }
        }
    }
    TextAction(stringResource(R.string.editor_delete_transfer), { store.dispatch(EditorAction.deleteTransfer(transfer.index)) }, icon = R.drawable.ic_delete, color = VitralTheme.colors.danger)
}

@Composable
private fun Endpoint(label: String, name: String, hue: Double, onClick: () -> Unit) = Row(
    Modifier.fillMaxWidth().clickable(role = Role.Button, onClick = onClick).heightIn(min = 44.dp).padding(horizontal = 15.dp),
    Arrangement.spacedBy(8.dp),
    Alignment.CenterVertically,
) {
    Text(label, Modifier.widthIn(min = 36.dp), color = VitralTheme.colors.inkMuted, style = VitralTheme.typography.captionSmall, fontWeight = FontWeight.Medium)
    TintDot(hue, 14.dp)
    Text(name, Modifier.weight(1f), style = VitralTheme.typography.detail, maxLines = 1, overflow = TextOverflow.Ellipsis)
    AppIcon(R.drawable.ic_chevron_right, null, size = 18.dp, tint = VitralTheme.colors.inkFaint)
}

@Composable
private fun TransferRelationships(store: EditorStore, transfer: Transfer) {
    val reverse by store.select { state -> state.transfers.firstOrNull { it.from == transfer.to && it.to == transfer.from } }
    SectionLabel(stringResource(R.string.editor_reverse_transfer), Modifier.padding(bottom = 4.dp))
    val back = reverse
    if (back == null) {
        TextAction(stringResource(R.string.editor_add_reverse_transfer), { store.dispatch(EditorAction.beginTransfer(Optional.of(transfer.to), Optional.of(transfer.from))) })
    } else {
        GlassPanel(shape = RoundedCornerShape(12.dp), contentPadding = PaddingValues(start = 14.dp, end = 4.dp)) {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Text("${back.name} · ${back.rateText}", Modifier.weight(1f), style = VitralTheme.typography.codeSmall)
                Text(
                    stringResource(R.string.editor_jump),
                    Modifier.clip(CircleShape).clickable(role = Role.Button) { store.dispatch(EditorAction.editTransfer(back.index)) }.padding(horizontal = 12.dp, vertical = 14.dp),
                    color = VitralTheme.accent.base,
                    style = VitralTheme.typography.detail,
                )
            }
        }
    }
}

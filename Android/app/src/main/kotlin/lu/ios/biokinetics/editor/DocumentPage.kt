package lu.ios.biokinetics.editor

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import java.util.Optional
import lu.ios.biokinetics.R
import lu.ios.biokinetics.shared.EditorAction
import lu.ios.biokinetics.shared.Nuclide
import lu.ios.biokinetics.ui.AppIcon
import lu.ios.biokinetics.ui.BarButton
import lu.ios.biokinetics.ui.IssueRow
import lu.ios.biokinetics.ui.NumberField
import lu.ios.biokinetics.ui.orNull
import lu.ios.vitral.Backdrop
import lu.ios.vitral.ChoiceGrid
import lu.ios.vitral.GlassPanel
import lu.ios.vitral.GlassTextField
import lu.ios.vitral.SwitchRow
import lu.ios.vitral.Tag
import lu.ios.vitral.TagColors
import lu.ios.vitral.VitralTheme

/** The document's own settings: always here, whatever is picked. */
@Composable
internal fun DocumentPage(store: EditorStore) = ScrollingPage {
    val isShowingRates by store.select { it.isShowingRates }
    val name by store.select { it.documentName }
    val summary by store.select { it.summary }
    val issues by store.select { it.issues.asList() }

    GlassPanel(Modifier.padding(bottom = 18.dp), shape = RoundedCornerShape(16.dp), contentPadding = PaddingValues(horizontal = 15.dp)) {
        SwitchRow(isShowingRates, { if (it != isShowingRates) store.dispatch(EditorAction.toggleRates()) }) { Text(stringResource(R.string.editor_show_rates_on_arrows)) }
    }
    Part(stringResource(R.string.common_name)) {
        GlassTextField(name, { store.dispatch(EditorAction.rename(it)) }, stringResource(R.string.common_model_name), Modifier.fillMaxWidth())
    }
    Part(stringResource(R.string.editor_description)) {
        GlassTextField(
            summary,
            { store.dispatch(EditorAction.describe(it)) },
            stringResource(R.string.editor_optional_description),
            Modifier.fillMaxWidth().heightIn(min = 84.dp),
            singleLine = false,
            maxLines = 5,
        )
    }
    if (issues.isNotEmpty()) {
        Part(stringResource(R.string.editor_issues)) { Rows(issues) { IssueRow(it, Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 10.dp)) } }
    }
    Variants(store)
    Field(store)
    Backdrops(store)
    Substances(store)
}

@Composable
private fun Variants(store: EditorStore) {
    val variants by store.select { it.variants.asList() }
    val editing by store.select { it.editingVariant.orNull() }
    val renaming by store.select { it.renamingVariant.orNull() }
    Part(stringResource(R.string.editor_variants)) {
        Rows(listOf(null) + variants) { variant ->
            if (variant != null && variant == renaming) VariantRename(store) else VariantRow(store, variant, isEditing = variant == editing)
        }
        TextAction(stringResource(R.string.editor_add_variant), { store.dispatch(EditorAction.addVariant(store.state.newVariantName)) })
    }
}

/** A variant, or the base model when there's none: a tap edits it. */
@Composable
private fun VariantRow(store: EditorStore, variant: String?, isEditing: Boolean) = Row(
    Modifier.fillMaxWidth().background(if (isEditing) VitralTheme.accent.base.copy(alpha = 0.06f) else Color.Transparent)
        .selectable(isEditing, role = Role.RadioButton) { store.dispatch(EditorAction.editVariant(Optional.ofNullable(variant))) }
        .heightIn(min = 48.dp).padding(start = 14.dp, end = if (variant == null) 14.dp else 2.dp),
    verticalAlignment = Alignment.CenterVertically,
) {
    Text(variant ?: stringResource(R.string.editor_base_model), Modifier.weight(1f), style = VitralTheme.typography.body)
    if (isEditing) AppIcon(R.drawable.ic_check, null, tint = VitralTheme.accent.base)
    if (variant != null) {
        RowButton(R.drawable.ic_edit, stringResource(R.string.common_edit), VitralTheme.colors.inkMuted) { store.dispatch(EditorAction.beginVariantRename(variant)) }
        RowButton(R.drawable.ic_do_not_disturb_on_fill, stringResource(R.string.common_delete), VitralTheme.colors.danger) { store.dispatch(EditorAction.deleteVariant(variant)) }
    }
}

@Composable
private fun VariantRename(store: EditorStore) {
    val name by store.select { it.variantName }
    val end = { store.dispatch(EditorAction.endVariantRename()) }
    Row(Modifier.padding(start = 14.dp, top = 6.dp, bottom = 6.dp), verticalAlignment = Alignment.CenterVertically) {
        GlassTextField(
            name,
            { store.dispatch(EditorAction.typeVariantName(it)) },
            stringResource(R.string.editor_variant_name),
            Modifier.weight(1f),
            keyboardOptions = KeyboardOptions(imeAction = ImeAction.Done),
            keyboardActions = KeyboardActions { end() },
        )
        BarButton(stringResource(R.string.common_done), end, strong = true)
        RowButton(R.drawable.ic_cancel_fill, stringResource(R.string.common_cancel), VitralTheme.colors.inkMuted) { store.dispatch(EditorAction.cancelVariantRename()) }
    }
}

@Composable
private fun Field(store: EditorStore) {
    val fields by store.select { it.fields.asList() }
    Part(stringResource(R.string.common_field)) {
        Rows(fields) { field ->
            Row(
                Modifier.fillMaxWidth().selectable(field.isSelected, role = Role.RadioButton) { store.dispatch(EditorAction.setField(field)) }.heightIn(min = 48.dp).padding(horizontal = 14.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(field.name, Modifier.weight(1f), style = VitralTheme.typography.body)
                if (field.isSelected) AppIcon(R.drawable.ic_check, null, tint = VitralTheme.accent.base)
            }
        }
    }
}

/** What the model is drawn on, each as a tile of itself: its field's own first. */
@Composable
private fun Backdrops(store: EditorStore) {
    val backdrops by store.select { it.backdrops.asList() }
    val shape = RoundedCornerShape(12.dp)
    Part(stringResource(R.string.editor_backdrop)) {
        ChoiceGrid(backdrops, backdrops.firstOrNull { it.isSelected }, { store.dispatch(EditorAction.setBackdrop(it)) }, 76.dp, { it.name }) { backdrop, isSelected ->
            Box(
                Modifier.fillMaxWidth().height(64.dp).clip(shape)
                    .border(if (isSelected) 2.5.dp else 0.5.dp, if (isSelected) VitralTheme.accent.base else VitralTheme.colors.hairline, shape),
                Alignment.BottomStart,
            ) {
                Backdrop(backdropStyle(backdrop.id))
                Tag(Modifier.padding(4.dp), TagColors(VitralTheme.colors.selectedSurface, VitralTheme.colors.ink)) { Text(backdrop.name, style = VitralTheme.typography.captionSmall, maxLines = 1, overflow = TextOverflow.Ellipsis) }
            }
        }
    }
}

@Composable
private fun Substances(store: EditorStore) {
    val nuclides by store.select { it.nuclides.asList() }
    val substance by store.select { it.substance }
    val substances by store.select { it.substances }
    val title by store.select { it.substancesLabel }
    Part(title) {
        if (nuclides.isEmpty()) {
            GlassPanel(Modifier.fillMaxWidth(), shape = RoundedCornerShape(16.dp)) {
                Text(
                    stringResource(R.string.editor_no_substances, substances),
                    Modifier.fillMaxWidth(),
                    color = VitralTheme.colors.inkMuted,
                    style = VitralTheme.typography.detail,
                    textAlign = TextAlign.Center,
                )
            }
        } else {
            Rows(nuclides) { Substance(store, it) }
        }
        TextAction(stringResource(R.string.editor_add, substance), { store.dispatch(EditorAction.addNuclide()) })
    }
}

@Composable
private fun Substance(store: EditorStore, nuclide: Nuclide) {
    val label by store.select { it.halfLifeLabel }
    val unit by store.select { it.timeUnit }
    val isHalfLifeRequired by store.select { it.isHalfLifeRequired }
    val id = nuclide.id
    Column(Modifier.padding(horizontal = 14.dp, vertical = 10.dp), Arrangement.spacedBy(6.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            GlassTextField(nuclide.name, { store.dispatch(EditorAction.renameNuclide(id, it)) }, stringResource(R.string.common_name), Modifier.weight(1f))
            if (nuclide.isDeletable) {
                RowButton(R.drawable.ic_do_not_disturb_on_fill, stringResource(R.string.common_delete), VitralTheme.colors.danger) { store.dispatch(EditorAction.deleteNuclide(id)) }
            }
        }
        Row(Modifier.heightIn(min = 44.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
            Text(label, color = VitralTheme.colors.inkMuted, style = VitralTheme.typography.captionSmall, fontWeight = FontWeight.Medium)
            if (nuclide.isRadioactive || isHalfLifeRequired) {
                NumberField(
                    label,
                    nuclide.halfLifeInput,
                    { store.dispatch(EditorAction.typeHalfLife(id, it)) },
                    { store.dispatch(EditorAction.endNumber()) },
                    Modifier.weight(1f),
                    suffix = { Text(unit) },
                )
            } else {
                Text(
                    stringResource(R.string.common_none),
                    Modifier.clickable(role = Role.Button) { store.dispatch(EditorAction.typeHalfLife(id, "1")) }.padding(vertical = 12.dp),
                    color = VitralTheme.colors.inkFaint,
                    style = VitralTheme.typography.codeSmall,
                )
            }
        }
        nuclide.countText.orNull()?.let { Text(it, color = VitralTheme.colors.inkFaint, style = VitralTheme.typography.captionSmall) }
    }
}

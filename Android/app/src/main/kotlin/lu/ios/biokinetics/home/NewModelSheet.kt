package lu.ios.biokinetics.home

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import lu.ios.biokinetics.R
import lu.ios.biokinetics.shared.FieldChoice
import lu.ios.biokinetics.shared.HomeAction
import lu.ios.biokinetics.shared.HomeState
import lu.ios.biokinetics.ui.AppIcon
import lu.ios.biokinetics.ui.BarButton
import lu.ios.biokinetics.ui.SheetBar
import lu.ios.biokinetics.ui.orNull
import lu.ios.vitral.AdaptiveSheet
import lu.ios.vitral.ButtonSize
import lu.ios.vitral.GlassTextField
import lu.ios.vitral.ListRow
import lu.ios.vitral.PanelList
import lu.ios.vitral.SecondaryButton
import lu.ios.vitral.SectionLabel
import lu.ios.vitral.VitralTheme
import org.swiftrex.compose.ViewStore

/** Names a new model and chooses its field; also where deleted samples come back from. */
@Composable
fun NewModelSheet(store: ViewStore<HomeState, HomeAction>) {
    val isCompact by store.select { it.isCompact }
    val fields by store.select { it.fields.asList() }
    val name by store.select { it.draftName }
    val restoreText by store.select { it.restoreSamplesText.orNull() }
    val cancel = { store.dispatch(HomeAction.cancelCreation()) }

    AdaptiveSheet(cancel, isCompact) {
        SheetBar(
            stringResource(R.string.home_new_model),
            dismiss = { BarButton(stringResource(R.string.common_cancel), cancel) },
            confirm = { BarButton(stringResource(R.string.common_create), { store.dispatch(HomeAction.create(store.state)) }, strong = true) },
        )
        Column(Modifier.verticalScroll(rememberScrollState()).padding(start = 20.dp, top = 8.dp, end = 20.dp, bottom = 32.dp)) {
            SectionLabel(stringResource(R.string.common_field))
            PanelList {
                fields.forEach { Field(it) { store.dispatch(HomeAction.setField(it)) } }
            }
            SectionLabel(stringResource(R.string.common_name), Modifier.padding(top = 24.dp))
            GlassTextField(name, { store.dispatch(HomeAction.setName(it)) }, stringResource(R.string.common_model_name), Modifier.fillMaxWidth())
            Hint(stringResource(R.string.home_rename_hint))

            restoreText?.let {
                SectionLabel(stringResource(R.string.home_sample_models), Modifier.padding(top = 28.dp))
                SecondaryButton({ store.dispatch(HomeAction.restoreSamples()) }, Modifier.fillMaxWidth(), size = ButtonSize.Medium) {
                    AppIcon(R.drawable.ic_restart_alt, null)
                    Text(it)
                }
                Hint(stringResource(R.string.home_restore_samples_hint))
            }
        }
    }
}

@Composable
private fun Field(field: FieldChoice, onSelect: () -> Unit) = ListRow(
    Modifier.selectable(field.isSelected, role = Role.RadioButton, onClick = onSelect),
    subtitle = { Text(field.words) },
    trailing = { if (field.isSelected) AppIcon(R.drawable.ic_check, null, tint = VitralTheme.accent.base) },
) { Text(field.name) }

@Composable
private fun Hint(text: String) =
    Text(text, Modifier.padding(horizontal = 4.dp, vertical = 8.dp), style = VitralTheme.typography.caption, color = VitralTheme.colors.inkFaint)

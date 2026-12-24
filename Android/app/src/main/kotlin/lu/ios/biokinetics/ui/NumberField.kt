package lu.ios.biokinetics.ui

import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import lu.ios.vitral.GlassTextField
import lu.ios.vitral.VitralTheme

/** A number's field. The shared code reads what is typed, and puts the last good number back when the field is left. */
@Composable
fun NumberField(
    label: String,
    value: String,
    onType: (String) -> Unit,
    onEnd: () -> Unit,
    modifier: Modifier = Modifier,
    placeholder: String = "0",
    keyboard: KeyboardType = KeyboardType.Decimal,
    isMonospaced: Boolean = false,
    suffix: (@Composable () -> Unit)? = null,
) {
    val focus = LocalFocusManager.current
    GlassTextField(
        value,
        onType,
        placeholder,
        modifier.semantics { contentDescription = label },
        textStyle = if (isMonospaced) VitralTheme.typography.code else VitralTheme.typography.body,
        suffix = suffix,
        keyboardOptions = KeyboardOptions(keyboardType = keyboard, imeAction = ImeAction.Done, autoCorrectEnabled = false),
        // Done only hides the keyboard: the field has to be left as well.
        keyboardActions = KeyboardActions { focus.clearFocus() },
        onEditingEnd = onEnd,
    )
}

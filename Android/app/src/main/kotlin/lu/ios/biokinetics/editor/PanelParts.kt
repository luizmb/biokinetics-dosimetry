package lu.ios.biokinetics.editor

import androidx.annotation.DrawableRes
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import lu.ios.biokinetics.R
import lu.ios.biokinetics.ui.AppIcon
import lu.ios.biokinetics.ui.Tint
import lu.ios.vitral.GlassPanel
import lu.ios.vitral.GlassTextField
import lu.ios.vitral.Hairline
import lu.ios.vitral.SectionLabel
import lu.ios.vitral.VitralTheme

/** A page of a panel, scrolling under its segments. */
@Composable
internal fun ScrollingPage(content: @Composable ColumnScope.() -> Unit) =
    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(start = 16.dp, top = 16.dp, end = 16.dp, bottom = 24.dp), content = content)

/** A labelled part of a page. */
@Composable
internal fun Part(label: String, content: @Composable ColumnScope.() -> Unit) = Column(Modifier.padding(bottom = 18.dp)) {
    SectionLabel(label, Modifier.padding(bottom = 4.dp))
    content()
}

/** Rows on one card, a line between each two. */
@Composable
internal fun <T> Rows(items: List<T>, row: @Composable (T) -> Unit) = GlassPanel(shape = RoundedCornerShape(16.dp), contentPadding = PaddingValues()) {
    items.forEachIndexed { index, item ->
        if (index > 0) Hairline()
        row(item)
    }
}

/** Something to do, as words after an icon. */
@Composable
internal fun TextAction(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    @DrawableRes icon: Int = R.drawable.ic_add_circle,
    color: Color = VitralTheme.accent.base,
    enabled: Boolean = true,
) = Row(
    modifier.clip(CircleShape).clickable(enabled, role = Role.Button, onClick = onClick).heightIn(min = 44.dp).padding(horizontal = 4.dp),
    Arrangement.spacedBy(8.dp),
    Alignment.CenterVertically,
) {
    AppIcon(icon, null, tint = color)
    Text(text, color = color, style = VitralTheme.typography.bodyStrong)
}

@Composable
internal fun RowButton(@DrawableRes icon: Int, description: String, color: Color, onClick: () -> Unit) =
    IconButton(onClick) { AppIcon(icon, description, tint = color) }

/** A compartment's colour. */
@Composable
internal fun TintDot(hue: Double, size: Dp) {
    val isDark = VitralTheme.colors.isDark
    Spacer(Modifier.size(size).background(Tint.background(hue, isDark), CircleShape).border(if (size > 30.dp) 1.dp else 0.5.dp, Tint.border(hue, isDark), CircleShape))
}

/** A number's field. The shared code reads what is typed, and puts the last good number back when the field is left. */
@Composable
internal fun NumberField(
    label: String,
    value: String,
    onType: (String) -> Unit,
    onEnd: () -> Unit,
    modifier: Modifier = Modifier,
    isMonospaced: Boolean = false,
    suffix: (@Composable () -> Unit)? = null,
) = GlassTextField(
    value,
    onType,
    placeholder = "0",
    modifier.semantics { contentDescription = label },
    textStyle = if (isMonospaced) VitralTheme.typography.code else VitralTheme.typography.body,
    suffix = suffix,
    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal, imeAction = ImeAction.Done, autoCorrectEnabled = false),
    onEditingEnd = onEnd,
)

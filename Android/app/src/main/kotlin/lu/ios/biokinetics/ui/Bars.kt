package lu.ios.biokinetics.ui

import androidx.annotation.DrawableRes
import androidx.compose.animation.animateColorAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import lu.ios.biokinetics.R
import lu.ios.vitral.Glass
import lu.ios.vitral.GlassIconButton
import lu.ios.vitral.VitralTheme
import lu.ios.vitral.glass

/** How tall a [ScreenBar] is, under the status bar. */
val ScreenBarHeight = 64.dp

/** A [TabBar]'s height and the room round it, over the navigation bar. */
val TabBarHeight = 84.dp

/** A screen's bar: the way back, its title, and what can be done there. */
@Composable
fun ScreenBar(title: String, onBack: () -> Unit, modifier: Modifier = Modifier, actions: @Composable RowScope.() -> Unit = {}) = Row(
    modifier.fillMaxWidth().heightIn(min = ScreenBarHeight).padding(horizontal = 16.dp, vertical = 8.dp),
    Arrangement.spacedBy(12.dp),
    Alignment.CenterVertically,
) {
    GlassIconButton(onBack) { AppIcon(R.drawable.ic_arrow_back, stringResource(R.string.common_back)) }
    Text(
        title,
        Modifier.weight(1f).semantics { heading() },
        style = VitralTheme.typography.bodyStrong,
        maxLines = 1,
        overflow = TextOverflow.Ellipsis,
    )
    actions()
}

/** One of a [TabBar]'s pages. */
class TabItem(val id: String, val title: String, @param:DrawableRes val icon: Int)

/** Pages to switch between, on a floating capsule of glass: icons over their names, or side by side on a wide screen. */
@Composable
fun TabBar(items: List<TabItem>, selected: String, onSelect: (String) -> Unit, isCompact: Boolean, modifier: Modifier = Modifier) = Row(
    modifier.padding(vertical = 10.dp).glass(Glass.Regular, CircleShape, elevated = true).padding(4.dp).selectableGroup(),
) {
    items.forEach { item ->
        val isSelected = item.id == selected
        val fill by animateColorAsState(if (isSelected) VitralTheme.colors.neutralSurface else Color.Transparent, label = "tab")
        val color by animateColorAsState(if (isSelected) VitralTheme.accent.base else VitralTheme.colors.ink, label = "tab text")
        val shape = Modifier.clip(CircleShape).background(fill).selectable(isSelected, role = Role.Tab) { onSelect(item.id) }
        if (isCompact) {
            Column(shape.widthIn(min = 96.dp).heightIn(min = 56.dp).padding(horizontal = 12.dp, vertical = 6.dp), Arrangement.Center, Alignment.CenterHorizontally) {
                AppIcon(item.icon, null, size = 24.dp, tint = color)
                Text(item.title, style = VitralTheme.typography.captionSmall, color = color, maxLines = 1)
            }
        } else {
            Row(shape.heightIn(min = 48.dp).padding(horizontal = 18.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
                AppIcon(item.icon, null, size = 22.dp, tint = color)
                Text(item.title, style = VitralTheme.typography.controlSmall, color = color, maxLines = 1)
            }
        }
    }
}

/** Something floating over the bottom of a screen, in the middle. */
@Composable
fun BottomBar(modifier: Modifier = Modifier, content: @Composable () -> Unit) = Box(modifier.fillMaxWidth(), Alignment.BottomCenter) { content() }

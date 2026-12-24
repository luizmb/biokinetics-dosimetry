package lu.ios.biokinetics.ui

import androidx.annotation.DrawableRes
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import java.util.Optional
import lu.ios.vitral.VitralTheme

fun <T : Any> Optional<T>.orNull(): T? = orElse(null)

@Composable
fun AppIcon(@DrawableRes icon: Int, description: String?, modifier: Modifier = Modifier, size: Dp = 20.dp, tint: Color = LocalContentColor.current) =
    Icon(painterResource(icon), description, modifier.size(size), tint)

/** A compartment's own colour in each of its roles, from its hue in degrees. */
object Tint {
    fun indicator(hue: Double, dark: Boolean) = color(hue, if (dark) 0.28f else 0.36f, if (dark) 0.52f else 0.50f)
    fun background(hue: Double, dark: Boolean) = color(hue, if (dark) 0.14f else 0.10f, if (dark) 0.36f else 0.97f)
    fun border(hue: Double, dark: Boolean) = color(hue, if (dark) 0.30f else 0.32f, if (dark) 0.60f else 0.70f)
    private fun color(hue: Double, saturation: Float, brightness: Float) = Color.hsv(hue.toFloat(), saturation, brightness)
}

/** A sheet's bar: its title between a way out and what it's for. */
@Composable
fun SheetBar(title: String, dismiss: (@Composable () -> Unit)? = null, confirm: (@Composable () -> Unit)? = null) {
    Box(Modifier.fillMaxWidth().heightIn(min = 56.dp).padding(horizontal = 8.dp), Alignment.Center) {
        Text(
            title,
            Modifier.padding(horizontal = 88.dp).semantics { heading() },
            style = VitralTheme.typography.bodyStrong,
            textAlign = TextAlign.Center,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
        Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween, Alignment.CenterVertically) {
            Box { dismiss?.invoke() }
            Box { confirm?.invoke() }
        }
    }
}

@Composable
fun BarButton(text: String, onClick: () -> Unit, strong: Boolean = false) = TextButton(onClick) {
    Text(text, color = VitralTheme.accent.base, style = VitralTheme.typography.control, fontWeight = if (strong) FontWeight.SemiBold else FontWeight.Normal)
}

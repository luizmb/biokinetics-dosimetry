package lu.ios.biokinetics.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import lu.ios.biokinetics.R
import lu.ios.biokinetics.shared.Issue
import lu.ios.vitral.VitralTheme

/** Something wrong with a model: what it is about, and what to do. */
@Composable
fun IssueRow(issue: Issue, modifier: Modifier = Modifier) = Row(modifier, Arrangement.spacedBy(8.dp), Alignment.Top) {
    val color = severityColor(issue.severity)
    AppIcon(issueIcon(issue.kind), null, Modifier.padding(top = 1.dp), size = 17.dp, tint = color)
    Text(issue.text, style = VitralTheme.typography.detail, color = color)
}

@Composable
fun severityColor(severity: String): Color = when (severity) {
    "error" -> Orange
    "warning" -> if (VitralTheme.colors.isDark) Color(0xFFFFD60A) else Color.hsv(43f, 0.8f, 0.6f)
    else -> VitralTheme.colors.inkMuted
}

val Orange = Color(0xFFFF9500)

private fun issueIcon(kind: String) = when (kind) {
    "intake" -> R.drawable.ic_download
    "fraction" -> R.drawable.ic_pie_chart
    "tracked" -> R.drawable.ic_visibility_off
    "half_life" -> R.drawable.ic_schedule
    "orphan" -> R.drawable.ic_hub
    "dangling" -> R.drawable.ic_link
    else -> R.drawable.ic_fork_right
}

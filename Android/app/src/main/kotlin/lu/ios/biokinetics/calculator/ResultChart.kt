package lu.ios.biokinetics.calculator

import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import lu.ios.biokinetics.R
import lu.ios.biokinetics.shared.CalculatorAction
import lu.ios.biokinetics.shared.ChartSeries
import lu.ios.biokinetics.shared.ChartTick
import lu.ios.biokinetics.shared.Issue
import lu.ios.biokinetics.shared.Remedy
import lu.ios.biokinetics.ui.AppIcon
import lu.ios.biokinetics.ui.IssueRow
import lu.ios.biokinetics.ui.orNull
import lu.ios.vitral.Banner
import lu.ios.vitral.BannerStyle
import lu.ios.vitral.ButtonSize
import lu.ios.vitral.GlassPill
import lu.ios.vitral.Hairline
import lu.ios.vitral.PrimaryButton
import lu.ios.vitral.SecondaryButton
import lu.ios.vitral.VitralTheme

/** The curves; or what stands in the way of them. */
@Composable
fun ResultChart(store: CalculatorStore, modifier: Modifier) {
    val issues by store.select { it.issues.asList() }
    val isCalculating by store.select { it.isCalculating }
    val error by store.select { it.error.orNull() }
    val remedies by store.select { it.remedies.asList() }
    val series by store.select { it.series.asList() }
    val (errors, others) = issues.partition { it.severity == "error" }
    val message = error

    when {
        errors.isNotEmpty() -> CannotCalculate(errors, others, modifier)
        isCalculating -> Column(modifier.fillMaxSize(), Arrangement.spacedBy(14.dp, Alignment.CenterVertically), Alignment.CenterHorizontally) {
            CircularProgressIndicator(color = VitralTheme.accent.base)
            Text(stringResource(R.string.common_calculating), color = VitralTheme.colors.inkMuted)
        }
        message != null && series.isEmpty() -> Column(modifier.fillMaxSize().padding(16.dp), Arrangement.spacedBy(12.dp, Alignment.CenterVertically), Alignment.CenterHorizontally) {
            AppIcon(R.drawable.ic_warning, null, size = 30.dp, tint = VitralTheme.colors.warning)
            Text(message, color = VitralTheme.colors.inkMuted, textAlign = TextAlign.Center)
            Remedies(remedies, store::dispatch)
        }
        series.isEmpty() -> Column(modifier.fillMaxSize()) {
            Issues(others, Modifier.padding(start = 16.dp, top = 12.dp, end = 16.dp))
            Hint(R.drawable.ic_vital_signs, stringResource(R.string.calc_tap_calculate), Modifier.weight(1f).fillMaxWidth())
        }
        else -> Column(modifier.fillMaxSize()) {
            Issues(others, Modifier.padding(start = 12.dp, top = 6.dp, end = 12.dp))
            // A stopped run: its valid part below, the reason and the fixes above it.
            message?.let {
                Column(Modifier.padding(start = 10.dp, top = 8.dp, end = 10.dp), Arrangement.spacedBy(8.dp)) {
                    Banner(BannerStyle.Warning) { Text(it) }
                    Remedies(remedies, store::dispatch)
                }
            }
            Curves(store, series, Modifier.weight(1f).fillMaxWidth().padding(horizontal = 6.dp, vertical = 8.dp))
            Legend(series, store::dispatch)
        }
    }
}

@Composable
private fun CannotCalculate(errors: List<Issue>, others: List<Issue>, modifier: Modifier) =
    Column(modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp), Arrangement.spacedBy(12.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
            AppIcon(R.drawable.ic_warning, null, size = 22.dp, tint = VitralTheme.colors.warning)
            Text(stringResource(R.string.calc_cannot_calculate), Modifier.semantics { heading() }, style = VitralTheme.typography.bodyStrong)
        }
        Hairline()
        errors.forEach { IssueRow(it) }
        if (others.isNotEmpty()) {
            Hairline()
            Text(stringResource(R.string.calc_also), style = VitralTheme.typography.sectionLabel, color = VitralTheme.colors.inkMuted)
            others.forEach { IssueRow(it) }
        }
    }

@Composable
private fun Issues(issues: List<Issue>, modifier: Modifier) {
    if (issues.isNotEmpty()) Column(modifier, Arrangement.spacedBy(4.dp)) { issues.forEach { IssueRow(it) } }
}

/** Side by side where they fit. */
@Composable
private fun Remedies(remedies: List<Remedy>, dispatch: (CalculatorAction) -> Unit) = FlowRow(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
    remedies.forEachIndexed { index, remedy ->
        val apply = { dispatch(CalculatorAction.apply(remedy)) }
        if (index == 0) {
            PrimaryButton(apply, size = ButtonSize.Small) { Text(remedy.title) }
        } else {
            SecondaryButton(apply, size = ButtonSize.Small) { Text(remedy.title) }
        }
    }
}

@Composable
private fun Legend(series: List<ChartSeries>, dispatch: (CalculatorAction) -> Unit) =
    Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(start = 14.dp, end = 14.dp, bottom = 8.dp), Arrangement.spacedBy(8.dp)) {
        series.forEach { curve ->
            GlassPill(
                { dispatch(CalculatorAction.toggleSeries(curve.id)) },
                Modifier.alpha(if (curve.isVisible) 1f else 0.5f).semantics { selected = curve.isVisible },
                contentPadding = PaddingValues(start = 8.dp, top = 6.dp, end = 12.dp, bottom = 6.dp),
            ) {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                    Spacer(Modifier.size(18.dp, 4.dp).background(curveColor(curve), CircleShape))
                    Text(curve.name, style = VitralTheme.typography.controlSmall, color = if (curve.isVisible) VitralTheme.colors.ink else VitralTheme.colors.inkFaint, maxLines = 1)
                }
            }
        }
    }

private fun curveColor(series: ChartSeries) = Color.hsv(series.hue.toFloat(), 0.65f, 0.62f)

/** What the chart covers, in its own units. */
private class Domain(val left: Double, val right: Double, val bottom: Double, val top: Double) {
    fun place(x: Double, y: Double, area: Rect) = Offset(across(x, area), area.bottom - ((y - bottom) / (top - bottom)).toFloat() * area.height)
    fun across(x: Double, area: Rect) = area.left + ((x - left) / (right - left)).toFloat() * area.width
}

/** Everything the axes mark and the curves reach, and never nothing. */
private fun domain(curves: List<DoubleArray>, xs: List<ChartTick>, ys: List<ChartTick>, end: Double): Domain {
    val across = xs.map { it.value } + end + curves.flatMap { if (it.isEmpty()) emptyList() else listOf(it[0], it[it.size - 2]) }
    val up = ys.map { it.value } + curves.flatMap { points -> (1 until points.size step 2).map { points[it] } }
    val (left, right) = across.min() to across.max()
    val (bottom, top) = (up.minOrNull() ?: 0.0) to (up.maxOrNull() ?: 1.0)
    return Domain(left, if (right > left) right else left + 1, bottom, if (top > bottom) top else bottom + 1)
}

@Composable
private fun Curves(store: CalculatorStore, series: List<ChartSeries>, modifier: Modifier) {
    val xTicks by store.select { it.xTicks.asList() }
    val yTicks by store.select { it.yTicks.asList() }
    val end by store.select { it.chartEnd }
    val stop by store.select { it.chartStop }
    val stopText by store.select { it.chartStopText.orNull() }
    val visible = remember(series) { series.filter { it.isVisible }.map { it.points() to curveColor(it) } }
    val shown = remember(visible, xTicks, yTicks, end) { domain(visible.map { it.first }, xTicks, yTicks, end) }

    val measurer = rememberTextMeasurer(64)
    val label = VitralTheme.typography.captionSmall.copy(color = VitralTheme.colors.inkMuted)
    val warning = VitralTheme.colors.warning
    val line = VitralTheme.colors.hairline
    val shade = VitralTheme.colors.ink.copy(alpha = 0.07f)
    val description = stringResource(R.string.calc_chart) + ": " + series.filter { it.isVisible }.joinToString { it.name }

    Spacer(
        modifier.semantics { contentDescription = description }.drawWithCache {
            val marks = xTicks.map { it.value to measurer.measure(it.label, label) }
            val levels = yTicks.map { it.value to measurer.measure(it.label, label) }
            val gap = 5.dp.toPx()
            val area = Rect(
                left = gap,
                top = (levels.firstOrNull()?.second?.size?.height ?: 0) / 2f,
                right = size.width - (levels.maxOfOrNull { it.second.size.width } ?: 0) - gap * 2,
                bottom = size.height - (marks.maxOfOrNull { it.second.size.height } ?: 0) - gap,
            )
            val curves = visible.map { (points, color) -> curve(List(points.size / 2) { shown.place(points[it * 2], points[it * 2 + 1], area) }) to color }
            val stopLabel = stopText?.let { measurer.measure(it, label.copy(color = warning)) }
            val dots = PathEffect.dashPathEffect(floatArrayOf(2.dp.toPx(), 2.dp.toPx()))
            val dashes = PathEffect.dashPathEffect(floatArrayOf(4.dp.toPx(), 3.dp.toPx()))
            val stroke = Stroke(2.dp.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round)

            onDrawBehind {
                // Past the stop nothing was computed: grey to the end of what was asked for.
                if (stop.isPresent) {
                    val from = shown.across(stop.asDouble, area)
                    drawRect(shade, Offset(from, area.top), Size(shown.across(end, area) - from, area.height))
                }
                levels.forEach { (value, text) ->
                    val y = shown.place(shown.left, value, area).y
                    drawLine(line, Offset(area.left, y), Offset(area.right + gap, y))
                    drawText(text, topLeft = Offset(area.right + gap * 1.5f, y - text.size.height / 2f))
                }
                var free = Float.NEGATIVE_INFINITY
                marks.forEach { (value, text) ->
                    val x = shown.across(value, area)
                    drawLine(line, Offset(x, area.top), Offset(x, area.bottom + gap), pathEffect = dots)
                    if (x >= free && x + text.size.width <= size.width) {
                        drawText(text, topLeft = Offset(x + gap / 2, area.bottom + gap / 2))
                        free = x + text.size.width + gap * 2
                    }
                }
                clipRect(area.left, area.top - stroke.width, area.right, area.bottom + stroke.width) {
                    curves.forEach { (path, color) -> drawPath(path, color, style = stroke) }
                }
                if (stop.isPresent) {
                    val x = shown.across(stop.asDouble, area)
                    drawLine(warning, Offset(x, area.top), Offset(x, area.bottom), 1.dp.toPx(), pathEffect = dashes)
                    stopLabel?.let {
                        // On the other side where it wouldn't fit.
                        val left = if (x + gap + it.size.width <= area.right) x + gap else x - gap - it.size.width
                        drawText(it, topLeft = Offset(left, area.top))
                    }
                }
            }
        },
    )
}

/** A smooth line through [points], left to right, that never rises or falls where they don't (monotone cubic). */
internal fun curve(points: List<Offset>): Path = Path().apply {
    if (points.isEmpty()) return@apply
    moveTo(points[0].x, points[0].y)
    val slopes = points.zipWithNext { a, b -> if (b.x > a.x) (b.y - a.y) / (b.x - a.x) else 0f }
    val tangents = points.indices.map { index ->
        val before = slopes.getOrNull(index - 1)
        val after = slopes.getOrNull(index)
        when {
            before == null || after == null -> before ?: after ?: 0f
            before * after <= 0 -> 0f
            else -> 2 * before * after / (before + after)
        }
    }
    points.zipWithNext().forEachIndexed { index, (a, b) ->
        val third = (b.x - a.x) / 3
        cubicTo(a.x + third, a.y + tangents[index] * third, b.x - third, b.y - tangents[index + 1] * third, b.x, b.y)
    }
}

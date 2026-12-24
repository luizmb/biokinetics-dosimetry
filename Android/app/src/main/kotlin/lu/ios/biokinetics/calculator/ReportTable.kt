package lu.ios.biokinetics.calculator

import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import lu.ios.biokinetics.R
import lu.ios.biokinetics.ui.AppIcon
import lu.ios.vitral.Hairline
import lu.ios.vitral.VitralTheme
import lu.ios.vitral.edgeFade

private val TimeColumn = 64.dp
private val DataColumn = 124.dp
private val CellPadding = 8.dp

/** The results as numbers: rows scroll under the names, and names and rows together sideways. */
@Composable
fun ReportTable(store: CalculatorStore, modifier: Modifier, contentPadding: PaddingValues) {
    val state = store.state
    val count = state.reportRowCount.toInt()
    val names = remember(state) { state.compartmentNames.asList() }
    if (count == 0) return Hint(R.drawable.ic_table_rows, stringResource(R.string.calc_run_to_see_report), modifier.fillMaxSize().padding(contentPadding))

    val width = TimeColumn + CellPadding * 2 + (DataColumn + CellPadding * 2) * names.size
    Column(modifier.fillMaxSize().horizontalScroll(rememberScrollState()).width(width)) {
        Row(Modifier.background(VitralTheme.colors.neutralSurface)) {
            Cell(stringResource(R.string.common_time, state.timeUnit), TimeColumn, VitralTheme.typography.sectionLabel, 6.dp)
            names.forEach { Cell(it, DataColumn, VitralTheme.typography.sectionLabel, 6.dp) }
        }
        Hairline()
        LazyColumn(Modifier.weight(1f).edgeFade(bottom = contentPadding.calculateBottomPadding()), contentPadding = contentPadding) {
            items(count) { index ->
                val values = remember(state, index) { state.reportValues(index.toLong()) }
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Cell(state.reportTime(index.toLong()), TimeColumn, VitralTheme.typography.codeSmall, 4.dp)
                    values.forEach { Cell(it, DataColumn, VitralTheme.typography.codeSmall, 4.dp, VitralTheme.colors.inkMuted) }
                }
                Hairline()
            }
        }
    }
}

@Composable
private fun Cell(text: String, width: Dp, style: TextStyle, vertical: Dp, color: Color = VitralTheme.colors.ink) =
    Text(text, Modifier.padding(horizontal = CellPadding, vertical = vertical).width(width), color, style = style, textAlign = TextAlign.End, maxLines = 1, overflow = TextOverflow.Ellipsis)

/** Nothing yet, and what to do about it. */
@Composable
internal fun Hint(icon: Int, text: String, modifier: Modifier) = Column(modifier, Arrangement.spacedBy(14.dp, Alignment.CenterVertically), Alignment.CenterHorizontally) {
    AppIcon(icon, null, size = 52.dp, tint = VitralTheme.colors.inkFaint)
    Text(text, Modifier.padding(horizontal = 24.dp), VitralTheme.colors.inkMuted, style = VitralTheme.typography.body, textAlign = TextAlign.Center)
}

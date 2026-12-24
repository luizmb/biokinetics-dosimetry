package lu.ios.biokinetics.calculator

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.expandHorizontally
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkHorizontally
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import lu.ios.biokinetics.R
import lu.ios.biokinetics.shared.BiokineticsApp
import lu.ios.biokinetics.shared.CalculatorAction
import lu.ios.biokinetics.shared.CalculatorState
import lu.ios.biokinetics.ui.BottomBar
import lu.ios.biokinetics.ui.ScreenBar
import lu.ios.biokinetics.ui.TabBar
import lu.ios.biokinetics.ui.TabBarHeight
import lu.ios.biokinetics.ui.TabItem
import lu.ios.vitral.Backdrop
import lu.ios.vitral.BackdropStyle
import lu.ios.vitral.GlassPanel
import lu.ios.vitral.GlassPill
import lu.ios.vitral.GlassScene
import lu.ios.vitral.Hairline
import lu.ios.vitral.PanelSide
import lu.ios.vitral.PanelToggle
import lu.ios.vitral.VitralTheme
import org.swiftrex.compose.StoreConnection
import org.swiftrex.compose.ViewStore
import org.swiftrex.compose.rememberViewStore

typealias CalculatorStore = ViewStore<CalculatorState, CalculatorAction>

/** Runs a model and shows what comes out: as curves, as a table, and to share. */
@Composable
fun CalculatorScreen(app: BiokineticsApp, onBack: () -> Unit) {
    val store = rememberViewStore(app) {
        StoreConnection<CalculatorState, CalculatorAction>(app.calculatorStore(), { CalculatorState.wrapMemoryAddressUnsafe(it) }) { it.`$memoryAddress`() }
    }
    val isCompact by store.select { it.isCompact }
    val page by store.select { it.page }

    GlassScene({ Backdrop(BackdropStyle.Plain) }, Modifier.fillMaxSize()) {
        if (isCompact) Compact(store, page, onBack) else Regular(store, page, onBack)
    }
}

/** A phone: a page at a time, the parameters among them. */
@Composable
private fun Compact(store: CalculatorStore, page: String, onBack: () -> Unit) = Box(Modifier.fillMaxSize()) {
    if (page == "parameters") Box(Modifier.fillMaxSize().parametersGround())
    Column(Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing)) {
        Bar(store, onBack)
        when (page) {
            "report" -> ReportTable(store, Modifier.weight(1f), PaddingValues(bottom = TabBarHeight))
            "parameters" -> Parameters(store, Modifier.weight(1f), PaddingValues(bottom = TabBarHeight)) {
                store.dispatch(CalculatorAction.calculate())
                store.dispatch(CalculatorAction.showPage("chart"))
            }
            else -> Results(store, Modifier.weight(1f).padding(start = 12.dp, end = 12.dp, bottom = TabBarHeight))
        }
    }
    Tabs(store, page, isCompact = true)
}

/** A tablet: the parameters beside the results. */
@Composable
private fun Regular(store: CalculatorStore, page: String, onBack: () -> Unit) = Row(Modifier.fillMaxSize()) {
    val isPanelOpen by store.select { it.isParameterPanelOpen }
    AnimatedVisibility(isPanelOpen, enter = expandHorizontally() + fadeIn(), exit = shrinkHorizontally() + fadeOut()) {
        Row {
            // As wide as on iOS, clear of a camera cutout on its side.
            Box(Modifier.fillMaxHeight().parametersGround().windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Start + WindowInsetsSides.Vertical)).width(300.dp)) {
                Parameters(store, Modifier.fillMaxSize(), PaddingValues()) { store.dispatch(CalculatorAction.calculate()) }
            }
            Hairline(orientation = Orientation.Vertical)
        }
    }
    val beside = if (isPanelOpen) Modifier.consumeWindowInsets(WindowInsets.safeDrawing.only(WindowInsetsSides.Start)) else Modifier
    Box(Modifier.weight(1f).fillMaxHeight().then(beside)) {
        Column(Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing)) {
            Bar(store, onBack) {
                PanelToggle(PanelSide.Start, isPanelOpen, { store.dispatch(CalculatorAction.toggleParameterPanel()) }, stringResource(R.string.calc_parameters))
            }
            if (page == "report") {
                ReportTable(store, Modifier.weight(1f), PaddingValues(bottom = TabBarHeight))
            } else {
                Results(store, Modifier.weight(1f).padding(start = 16.dp, end = 16.dp, bottom = TabBarHeight))
            }
        }
        Tabs(store, if (page == "parameters") "chart" else page, isCompact = false)
    }
}

@Composable
private fun Bar(store: CalculatorStore, onBack: () -> Unit, panelToggle: @Composable () -> Unit = {}) {
    val name by store.select { it.documentName }
    val isExportable by store.select { it.isExportable }
    ScreenBar(name, onBack) {
        panelToggle()
        if (isExportable) ShareResults(store)
    }
}

@Composable
private fun Tabs(store: CalculatorStore, page: String, isCompact: Boolean) {
    val chart = TabItem("chart", stringResource(R.string.calc_chart), R.drawable.ic_vital_signs)
    val report = TabItem("report", stringResource(R.string.calc_report), R.drawable.ic_table_rows)
    val parameters = TabItem("parameters", stringResource(R.string.calc_parameters), R.drawable.ic_tune)
    BottomBar(Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing)) {
        TabBar(if (isCompact) listOf(chart, report, parameters) else listOf(chart, report), page, { store.dispatch(CalculatorAction.showPage(it)) }, isCompact)
    }
}

/** The curves, with the axes' scales over them. */
@Composable
private fun Results(store: CalculatorStore, modifier: Modifier) = GlassPanel(modifier.fillMaxWidth(), shape = RoundedCornerShape(20.dp), contentPadding = PaddingValues()) {
    val hasCurves by store.select { it.series.isNotEmpty() && !it.isCalculating }
    if (hasCurves) {
        val isLogX by store.select { it.isLogX }
        val isLogY by store.select { it.isLogY }
        val logX by store.select { it.logXText }
        val logY by store.select { it.logYText }
        Row(Modifier.fillMaxWidth().padding(start = 12.dp, top = 10.dp, end = 12.dp), Arrangement.spacedBy(7.dp, Alignment.End)) {
            ScalePill(logX, isLogX) { store.dispatch(CalculatorAction.setLogX(!isLogX)) }
            ScalePill(logY, isLogY) { store.dispatch(CalculatorAction.setLogY(!isLogY)) }
        }
    }
    ResultChart(store, Modifier.weight(1f))
}

@Composable
private fun ScalePill(text: String, isLog: Boolean, onClick: () -> Unit) =
    GlassPill(onClick, active = isLog, contentPadding = remember { PaddingValues(horizontal = 13.dp, vertical = 7.dp) }) {
        Text(text, style = VitralTheme.typography.controlSmall, color = if (isLog) VitralTheme.accent.base else VitralTheme.colors.inkMuted)
    }

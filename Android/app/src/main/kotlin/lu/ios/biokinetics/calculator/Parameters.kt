package lu.ios.biokinetics.calculator

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import java.util.Optional
import kotlin.math.abs
import lu.ios.biokinetics.R
import lu.ios.biokinetics.shared.CalculatorAction
import lu.ios.biokinetics.ui.AppIcon
import lu.ios.biokinetics.ui.Orange
import lu.ios.biokinetics.ui.orNull
import lu.ios.vitral.Banner
import lu.ios.vitral.BannerStyle
import lu.ios.vitral.GlassTextField
import lu.ios.vitral.JumpStepper
import lu.ios.vitral.PrimaryButton
import lu.ios.vitral.RadioGroup
import lu.ios.vitral.SectionLabel
import lu.ios.vitral.SegmentedControl
import lu.ios.vitral.VitralTheme
import lu.ios.vitral.edgeFade

/** What the parameters lie on: a shade off the page. */
@Composable
fun Modifier.parametersGround() = background(if (VitralTheme.colors.isDark) Color(0xFF1C1C1E) else Color(0xFFF2F2F7))

/** How to run the model, with the button that runs it floating over the end of the list. */
@Composable
fun Parameters(store: CalculatorStore, modifier: Modifier, contentPadding: PaddingValues, onCalculate: () -> Unit) = Box(modifier) {
    val density = LocalDensity.current
    var barHeight by remember { mutableStateOf(96.dp) }
    val bottom = barHeight + contentPadding.calculateBottomPadding()

    Column(
        Modifier.fillMaxSize().edgeFade(bottom = bottom).verticalScroll(rememberScrollState()).padding(start = 18.dp, top = 18.dp, end = 18.dp, bottom = bottom),
    ) {
        Text(stringResource(R.string.calc_parameters), Modifier.padding(bottom = 12.dp).semantics { heading() }, style = VitralTheme.typography.title)
        Variant(store)
        Method(store)
        Times(store)
        MethodSettings(store)
    }
    Column(
        Modifier.align(Alignment.BottomCenter).padding(contentPadding).onSizeChanged { barHeight = with(density) { it.height.toDp() } }
            .padding(start = 18.dp, top = 10.dp, end = 18.dp, bottom = 12.dp),
        Arrangement.spacedBy(10.dp),
    ) { CalculateButton(store, onCalculate) }
}

@Composable
private fun CalculateButton(store: CalculatorStore, onCalculate: () -> Unit) {
    val estimate by store.select { it.estimateText.orNull() }
    val tone by store.select { it.estimateTone }
    val text by store.select { it.calculateText }
    val isReady by store.select { it.isReadyToCalculate }
    val isCalculating by store.select { it.isCalculating }
    estimate?.let { message ->
        val style = when (tone) {
            "error" -> BannerStyle.Error
            "warning" -> BannerStyle.Warning
            else -> BannerStyle.Neutral
        }
        Banner(style) { Text(message) }
    }
    PrimaryButton(onCalculate, Modifier.fillMaxWidth(), enabled = isReady, loading = isCalculating) {
        AppIcon(R.drawable.ic_play_arrow, null)
        Text(text)
    }
}

@Composable
private fun Variant(store: CalculatorStore) {
    val variants by store.select { it.variants.asList() }
    val selected by store.select { it.selectedVariant }
    if (variants.isEmpty()) return
    val base = stringResource(R.string.editor_base_model)
    Section(stringResource(R.string.calc_variant)) {
        RadioGroup(listOf(Optional.empty<String>()) + variants.map { Optional.of(it) }, selected, { store.dispatch(CalculatorAction.selectVariant(it)) }) {
            Text(it.orElse(base))
        }
    }
}

@Composable
private fun Method(store: CalculatorStore) {
    val solver by store.select { it.solver }
    val isSemigroup by store.select { it.isSemigroup }
    Section(stringResource(R.string.calc_method)) {
        RadioGroup(listOf("birchall", "rk4", "rk45"), solver, { store.dispatch(actionFor(it)) }) {
            // Names, the same in every language.
            Text(if (it == "birchall") "Birchall" else if (it == "rk4") "Runge-Kutta 4" else "Runge-Kutta 45")
        }
    }
    if (solver == "birchall") {
        Section(stringResource(R.string.calc_composition)) {
            RadioGroup(
                listOf(false, true),
                isSemigroup,
                { store.dispatch(CalculatorAction.useBirchall(it)) },
                detail = { Text(stringResource(if (it) R.string.calc_fast else R.string.calc_exact)) },
            ) { Text(stringResource(if (it) R.string.calc_semigroup else R.string.calc_per_time)) }
        }
    }
}

private fun actionFor(method: String) = when (method) {
    "rk4" -> CalculatorAction.useRungeKutta4()
    "rk45" -> CalculatorAction.useRungeKutta45()
    else -> CalculatorAction.useBirchall(false)
}

@Composable
private fun Times(store: CalculatorStore) {
    val unit by store.select { it.timeUnit }
    val duration by store.select { it.duration }
    val durationText by store.select { it.durationText }
    val every by store.select { it.reportEveryText }
    val minus = stringResource(R.string.calc_minus)
    val plus = stringResource(R.string.calc_plus)
    Section(stringResource(R.string.calc_duration, unit)) {
        JumpStepper(
            duration.toInt(),
            { store.dispatch(CalculatorAction.setDuration(it.toLong())) },
            { step -> (if (step < 0) minus else plus).format(store.state.durationStepText(abs(step).toLong()), unit) },
            coarse = 20,
            text = { durationText },
        )
    }
    NumberSection(
        stringResource(R.string.calc_report_every, unit),
        every,
        { store.dispatch(CalculatorAction.typeReportEvery(it)) },
        { store.dispatch(CalculatorAction.endReportEvery()) },
    )
}

/** What only the chosen method asks for. */
@Composable
private fun MethodSettings(store: CalculatorStore) {
    val solver by store.select { it.solver }
    val unit by store.select { it.timeUnit }
    if (solver == "rk4") {
        val step by store.select { it.integrationStepText }
        val hint by store.select { it.integrationStepHint.orNull() }
        val isUnstable by store.select { it.isIntegrationStepUnstable }
        NumberSection(
            stringResource(R.string.calc_integration_step, unit),
            step,
            { store.dispatch(CalculatorAction.typeIntegrationStep(it)) },
            { store.dispatch(CalculatorAction.endIntegrationStep()) },
            note = hint,
            noteColor = if (isUnstable) VitralTheme.colors.danger else VitralTheme.colors.inkMuted,
        )
    }
    if (solver == "rk45") {
        val tolerance by store.select { it.toleranceText }
        NumberSection(
            stringResource(R.string.calc_tolerance),
            tolerance,
            { store.dispatch(CalculatorAction.typeTolerance(it)) },
            { store.dispatch(CalculatorAction.endTolerance()) },
            // "1e-13" needs its e and its minus.
            keyboard = KeyboardType.Ascii,
        )
        StepBudget(store, unit)
    }
}

@Composable
private fun StepBudget(store: CalculatorStore, unit: String) {
    val isManual by store.select { it.isBudgetManual }
    val steps by store.select { it.manualStepsText }
    val hint by store.select { it.stepBudgetHint.orNull() }
    val warning by store.select { it.stepBudgetWarning.orNull() }
    SectionLabel(stringResource(R.string.calc_step_budget))
    SegmentedControl(
        listOf(false, true),
        isManual,
        { store.dispatch(if (it) CalculatorAction.useManualBudget(store.state) else CalculatorAction.useAutomaticBudget()) },
        Modifier.fillMaxWidth(),
    ) { Text(stringResource(if (it) R.string.common_manual else R.string.common_automatic)) }
    if (isManual) {
        Spacer(Modifier.height(12.dp))
        val label = stringResource(R.string.calc_max_steps, unit)
        SectionLabel(label)
        NumberInput(label, steps, { store.dispatch(CalculatorAction.typeManualSteps(it)) }, { store.dispatch(CalculatorAction.endManualSteps()) }, KeyboardType.Number)
    }
    Note(warning ?: hint, if (warning == null) VitralTheme.colors.inkMuted else Orange)
}

@Composable
private fun Section(label: String, content: @Composable () -> Unit) = Column(Modifier.padding(bottom = 18.dp)) {
    SectionLabel(label)
    content()
}

@Composable
private fun NumberSection(
    label: String,
    value: String,
    onType: (String) -> Unit,
    onEnd: () -> Unit,
    keyboard: KeyboardType = KeyboardType.Decimal,
    note: String? = null,
    noteColor: Color = VitralTheme.colors.inkMuted,
) = Column {
    SectionLabel(label)
    NumberInput(label, value, onType, onEnd, keyboard)
    Note(note, noteColor)
}

/** A number's field. The shared code reads what is typed and puts back the last good number when the field is left. */
@Composable
private fun NumberInput(label: String, value: String, onType: (String) -> Unit, onEnd: () -> Unit, keyboard: KeyboardType) = GlassTextField(
    value,
    onType,
    placeholder = "",
    Modifier.fillMaxWidth().semantics { contentDescription = label },
    textStyle = VitralTheme.typography.code,
    keyboardOptions = KeyboardOptions(keyboardType = keyboard, imeAction = ImeAction.Done, autoCorrectEnabled = false),
    onEditingEnd = onEnd,
)

/** A line under a field: what the model allows, or a warning. */
@Composable
private fun Note(text: String?, color: Color) =
    if (text == null) Spacer(Modifier.height(18.dp)) else Text(text, Modifier.padding(start = 4.dp, top = 6.dp, end = 4.dp, bottom = 18.dp), style = VitralTheme.typography.detail, color = color)

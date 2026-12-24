import Foundation
import AppDomain
import CalculatorFeature
import Domain
import Solver
import SwiftRex
import SwiftRexTesting
import Testing
import Localization

/// What a text says in English.
private let english = L.localizer(Locale(identifier: "en_US"))

// MARK: - Behavior tests

/// Tests that verify the CalculatorFeature state machine in isolation (no UI),
/// using the real behavior and a mock environment that returns fixed results.
@Suite("CalculatorFeature Behavior")
@MainActor
struct CalculatorFeatureBehaviorTests {

    // MARK: - Test fixtures

    private let doc = ModelDocument.validation
    /// The same model, in a field that works in hours.
    private var pharmacology: ModelDocument {
        var document = ModelDocument.validation
        document.field = .pharmacology
        return document
    }
    private let mockResults: [[Double]] = [
        [1.0, 0.0, 0.0],
        [0.905, 0.090, 0.005],
        [0.820, 0.162, 0.018],
    ]
    private var env: CalculatorFeature.Environment {
        .succeeds(with: mockResults)
    }
    private var rk45State: CalculatorFeature.State {
        var state = CalculatorFeature.initialState(with: ())
        state.solver = .rungeKutta45(tolerance: 1e-13, budget: .automatic)
        return state
    }
    private func store(
        initial: CalculatorFeature.State = CalculatorFeature.initialState(with: ())
    ) -> TestStore<CalculatorFeature.Action, CalculatorFeature.State, CalculatorFeature.Environment> {
        TestStore(initial: initial, behavior: CalculatorFeature.behavior(), environment: env)
    }

    // MARK: - Initial state

    @Test func initialState() {
        let s = CalculatorFeature.initialState(with: ())
        #expect(s.results == nil)
        #expect(!s.isCalculating)
        #expect(s.error == nil)
        #expect(s.logX == true)
        #expect(s.logY == true)
        // Parameters is pre-selected on open (13dcbd7) so the calculator opens showing
        // configuration, not an empty chart — .chart here predates that decision.
        #expect(s.activeView == .parameters)
        #expect(s.isParamPanelVisible == true)
        #expect(s.visibleSeriesIds.isEmpty)
    }

    // MARK: - .load

    @Test func loadSetsDocumentAndClearsResultsAndError() {
        var initial = CalculatorFeature.initialState(with: ())
        initial.results = mockResults
        initial.error = "previous error"
        initial.isCalculating = true

        store(initial: initial).dispatch(.load(doc)) { state in
            state.document = doc
            state.results = nil
            state.error = nil
            state.isCalculating = false
            state.visibleSeriesIds = Set(doc.model.compartments.filter(\.follow).map(\.id))
        }
    }

    @Test func loadSetsVisibleSeriesFromFollowedCompartments() {
        store().dispatch(.load(doc)) { state in
            let followed = Set(doc.model.compartments.filter(\.follow).map(\.id))
            state.document = doc
            state.results = nil
            state.error = nil
            state.isCalculating = false
            state.visibleSeriesIds = followed
        }
    }

    // MARK: - .calculate

    @Test func calculateSetsIsCalculatingThenDeliversResultsViaEffect() async {
        var initial = CalculatorFeature.initialState(with: ())
        initial.document = doc
        let s = store(initial: initial)

        s.dispatch(.calculate) { $0.isCalculating = true; $0.error = nil }
        await s.runEffects()
        s.receive(CalculatorFeature.Action.prism.resultsReady) { results, state in
            state.results = results
            state.isCalculating = false
        }
    }

    @Test func calculateClearsExistingError() async {
        var initial = CalculatorFeature.initialState(with: ())
        initial.document = doc
        initial.error = "stale error"
        let s = store(initial: initial)

        s.dispatch(.calculate) { $0.isCalculating = true; $0.error = nil }
        await s.runEffects()
        s.receive(CalculatorFeature.Action.prism.resultsReady) { results, state in
            state.results = results
            state.isCalculating = false
        }
    }

    // MARK: - .resultsReady / .resultsFailed

    @Test func resultsReadyStoresDataAndClearsIsCalculating() {
        var initial = CalculatorFeature.initialState(with: ())
        initial.isCalculating = true
        store(initial: initial).dispatch(.resultsReady(mockResults)) { state in
            state.results = mockResults
            state.isCalculating = false
        }
    }

    @Test func resultsFailedStoresErrorAndClearsIsCalculating() {
        var initial = CalculatorFeature.initialState(with: ())
        initial.isCalculating = true
        store(initial: initial).dispatch(.resultsFailed("solver overflow")) { state in
            state.error = "solver overflow"
            state.isCalculating = false
        }
    }

    // MARK: - Parameter setters

    @Test func setSolverToBirchall() {
        store().dispatch(.setSolver(.birchall(composition: .perTime))) {
            $0.solver = .birchall(composition: .perTime)
        }
    }

    @Test func setSolverToRungeKutta4() async {
        let s = store()
        s.dispatch(.setSolver(.rungeKutta4(stepSize: 0.5))) { $0.solver = .rungeKutta4(stepSize: 0.5) }
        await s.runEffects()
        s.receive(CalculatorFeature.Action.prism.integrationStepResolved) { pair, state in
            state.integrationStepText = pair.1
        }
        #expect(s.state.integrationStepText == "0.5")
    }

    @Test func setSolverToRungeKutta45() async {
        let s = store()
        s.dispatch(.setSolver(.rungeKutta45(tolerance: 1e-8, budget: .automatic))) {
            $0.solver = .rungeKutta45(tolerance: 1e-8, budget: .automatic)
        }
        // The tolerance's text is written by the world's formatter, in the effect.
        await s.runEffects()
        s.receive(CalculatorFeature.Action.prism.toleranceResolved) { _, state in
            state.toleranceText = "1e-8"
        }
    }

    // The reporting interval and the solver's own step are separate settings.

    @Test func integrationStepTextSetsRK4StepNotTheReportingInterval() async {
        var initial = CalculatorFeature.initialState(with: ())
        initial.solver = .rungeKutta4(stepSize: 0.01)
        let s = store(initial: initial)
        s.dispatch(.setIntegrationStepText("0.005")) { _ in }
        await s.runEffects()
        s.receive(CalculatorFeature.Action.prism.integrationStepResolved) { _, state in
            state.integrationStepText = "0.005"
            state.solver = .rungeKutta4(stepSize: 0.005)
        }
        #expect(s.state.stepSize == 1.0)
    }

    @Test func setStepBudgetChangesOnlyRK45() {
        var initial = CalculatorFeature.initialState(with: ())
        initial.solver = .rungeKutta45(tolerance: 1e-13, budget: .automatic)
        store(initial: initial).dispatch(.setStepBudget(.manual(stepsPerDay: 54))) {
            $0.solver = .rungeKutta45(tolerance: 1e-13, budget: .manual(stepsPerDay: 54))
            $0.manualStepsText = "54"
        }
    }

    @Test func manualStepsTextSetsTheCap() {
        var initial = CalculatorFeature.initialState(with: ())
        initial.solver = .rungeKutta45(tolerance: 1e-13, budget: .manual(stepsPerDay: 54))
        store(initial: initial).dispatch(.setManualStepsText("5")) {
            $0.manualStepsText = "5"
            $0.solver = .rungeKutta45(tolerance: 1e-13, budget: .manual(stepsPerDay: 5))
        }
    }

    @Test func aFailedRunOffersItsFixes() async {
        var initial = CalculatorFeature.initialState(with: ())
        initial.document = doc
        initial.solver = .rungeKutta45(tolerance: 1e-13, budget: .manual(stepsPerDay: 5))
        let s = store(initial: initial)
        s.dispatch(.solveFailed(.stepBudgetExhausted(reachedDay: 40, finalDay: 200, steps: 3_000, partial: []))) {
            $0.solveFailure = .stepBudgetExhausted(reachedDay: 40, finalDay: 200, steps: 3_000, partial: [])
        }
        let vs = CalculatorFeature.mapState(env)(s.state)
        #expect(vs.remedies == [.useAutomaticBudget, .useBirchall])
        #expect(vs.error.map { english($0) }?.hasPrefix("RK45 stopped at 40.0 of 200 d") == true)
    }

    /// What ran before the stop becomes the results, marked as partial: the chart, the report
    /// and both exports stop at the day it reached.
    @Test func aStoppedRunKeepsWhatItComputed() {
        var initial = CalculatorFeature.initialState(with: ())
        initial.document = doc
        initial.solver = .rungeKutta45(tolerance: 1e-13, budget: .manual(stepsPerDay: 5))
        let partial = Array(mockResults.prefix(2))
        let failure = SolveError.stepBudgetExhausted(reachedDay: 1.5, finalDay: 200, steps: 3_000, partial: partial)
        let s = store(initial: initial)
        s.dispatch(.solveFailed(failure)) {
            $0.solveFailure = failure
            $0.results = partial
        }
        let vs = CalculatorFeature.mapState(env)(s.state)
        #expect(vs.stoppedAt == 1.5)
        #expect(vs.stoppedLabel != nil)
        #expect(vs.reportRows.count == 2)
        #expect(vs.csvExportInput?.note?.hasPrefix("Partial run: stopped at") == true)
        #expect(vs.pdfExportInput?.note == vs.csvExportInput?.note)
        #expect(vs.error.map { english($0) }?.contains("the results cover the time it reached") == true)
    }

    @Test func aStopWithNothingComputedHasNoResults() {
        let failure = SolveError.stepUnderflow(day: 0, partial: [])
        store().dispatch(.solveFailed(failure)) { $0.solveFailure = failure }
    }

    @Test func aRemedyChangesTheSettingsAndRunsAgain() async {
        var initial = CalculatorFeature.initialState(with: ())
        initial.solver = .rungeKutta45(tolerance: 1e-13, budget: .manual(stepsPerDay: 5))
        initial.solveFailure = .stepBudgetExhausted(reachedDay: 40, finalDay: 200, steps: 3_000, partial: [])
        let s = store(initial: initial)
        s.dispatch(.applyRemedy(.useAutomaticBudget)) { $0.solver = .rungeKutta45(tolerance: 1e-13, budget: .automatic) }
        await s.runEffects()
        s.receive(CalculatorFeature.Action.prism.calculate) { _, state in
            state.isCalculating = true
            state.solveFailure = nil
        }
        await s.runEffects()
        s.receive(CalculatorFeature.Action.prism.resultsReady) { data, state in
            state.results = data
            state.isCalculating = false
        }
        #expect(s.state.solveFailure == nil)
        #expect(s.state.results == mockResults)
    }

    /// The model's limits reach the fields before anything runs.
    @Test func anUnstableStepIsCaughtAtTheField() {
        var state = CalculatorFeature.initialState(with: ())
        state.document = doc
        state.solver = .rungeKutta4(stepSize: 50)
        let vs = CalculatorFeature.mapState(env)(state)
        #expect(vs.integrationStepIsUnstable)
        #expect(vs.integrationStepHint.map { english($0) }?.hasPrefix("Stable below") == true)
        state.solver = .rungeKutta4(stepSize: 0.01)
        #expect(!CalculatorFeature.mapState(env)(state).integrationStepIsUnstable)
    }

    @Test func aLowManualCapSaysWhereItWillStop() {
        var state = CalculatorFeature.initialState(with: ())
        state.document = doc
        state.solver = .rungeKutta45(tolerance: 1e-13, budget: .automatic)
        let automatic = CalculatorFeature.mapState(env)(state)
        #expect(automatic.stepBudgetWarning == nil)
        #expect(automatic.stepBudgetHint.map { english($0) }?.hasPrefix("This model needs about") == true)
        state.finalDay = 1_000_000
        state.solver = .rungeKutta45(tolerance: 1e-13, budget: .manual(stepsPerDay: 0))
        #expect(CalculatorFeature.mapState(env)(state).stepBudgetWarning != nil)
    }

    @Test func toleranceTextReadsExponentNotation() async {
        var initial = CalculatorFeature.initialState(with: ())
        initial.solver = .rungeKutta45(tolerance: 1e-13, budget: .automatic)
        let s = store(initial: initial)
        s.dispatch(.setToleranceText("1e-11")) { _ in }
        await s.runEffects()
        s.receive(CalculatorFeature.Action.prism.toleranceResolved) { _, state in
            state.toleranceText = "1e-11"
            state.solver = .rungeKutta45(tolerance: 1e-11, budget: .automatic)
        }
    }

    // Typed text is never rewritten; leaving the field formats it.

    @Test func typingIsNeverRewrittenEvenOnTheWayThroughAnInvalidValue() async {
        let s = store()
        for typed in ["0,", "0", ""] {
            s.dispatch(.setStepSizeText(typed)) { _ in }
            await s.runEffects()
            s.receive(CalculatorFeature.Action.prism.stepSizeResolved) { _, state in state.stepSizeText = typed }
        }
        #expect(s.state.stepSize == 1.0)
    }

    @Test func leavingTheFieldFormatsTheLastGoodValue() async {
        var initial = CalculatorFeature.initialState(with: ())
        initial.stepSize = 0.5
        initial.stepSizeText = "0,"
        let s = store(initial: initial)
        s.dispatch(.commitField(.reportEvery)) { _ in }
        await s.runEffects()
        s.receive(CalculatorFeature.Action.prism.fieldFormatted) { pair, state in state.stepSizeText = pair.1 }
        #expect(s.state.stepSizeText == "0.5")
    }

    @Test func toleranceOutOfRangeWhileTypingKeepsTheTextAndTheLastValue() async {
        let s = store(initial: rk45State)
        s.dispatch(.setToleranceText("1e-1")) { _ in }
        await s.runEffects()
        s.receive(CalculatorFeature.Action.prism.toleranceResolved) { _, state in state.toleranceText = "1e-1" }
        #expect(s.state.solver == .rungeKutta45(tolerance: 1e-13, budget: .automatic))
        s.dispatch(.commitField(.tolerance)) { _ in }
        await s.runEffects()
        s.receive(CalculatorFeature.Action.prism.fieldFormatted) { _, state in state.toleranceText = "1e-13" }
    }

    @Test func solverFailuresReadAsAdvice() {
        let format: (Double, Int) -> String = { value, digits in String(format: "%.\(digits)f", value) }
        let days = ModelField.generic.units
        #expect(english(CalculatorFeature.message(for: .unstableStep(step: 1, stableLimit: 0.0627), format: format, units: days))
            == "An RK4 step of 1.0000 d is unstable for this model. Use a step below 0.063 d, or Birchall.")
        #expect(english(CalculatorFeature.message(
            for: .stepBudgetExhausted(reachedDay: 835.9, finalDay: 1001, steps: 900, partial: []), format: format, units: days
        )) == "RK45 stopped at 835.9 of 1001 d after 900 steps. Raise the step budget, or use Birchall.")
    }

    /// The solver reports days; a field that works in hours reads hours.
    @Test func solverFailuresReadInTheFieldsUnit() {
        let format: (Double, Int) -> String = { value, digits in String(format: "%.\(digits)f", value) }
        #expect(english(CalculatorFeature.message(
            for: .stepUnderflow(day: 0.5, partial: []), format: format, units: ModelField.pharmacology.units
        )) == "RK45 could not take a step at 12.0 h. Use Birchall for this model.")
    }

    @Test func setDurationWithValidValueUpdatesDirectly() {
        store().dispatch(.setDuration(365)) { $0.finalDay = 365 }
    }

    @Test func setDurationWithZeroClampsToOne() {
        store().dispatch(.setDuration(0)) { $0.finalDay = 1 }
    }

    @Test func setDurationWithNegativeClampsToOne() {
        store().dispatch(.setDuration(-10)) { $0.finalDay = 1 }
    }

    /// A field in hours takes its duration in hours and runs it in days.
    @Test func setDurationTakesTheFieldsUnit() {
        store(initial: CalculatorFeature.State(document: pharmacology)).dispatch(.setDuration(48)) { $0.finalDay = 2 }
    }

    /// The defaults are 200 and 1 of the field's own unit: hours for pharmacology.
    @Test func defaultsAreInTheFieldsUnit() {
        let state = CalculatorFeature.State(document: pharmacology)
        #expect(state.finalDay == 200.0 / 24)
        #expect(state.stepSize == 1.0 / 24)
        let vs = CalculatorFeature.mapState(env)(state)
        #expect(vs.duration == 200)
        #expect(vs.durationText == "200")
        #expect(vs.units.time == .hours)
    }

    /// Typed in hours, held in days.
    @Test func reportEveryIsTypedInTheFieldsUnit() async {
        let s = store(initial: CalculatorFeature.State(document: pharmacology))
        s.dispatch(.setStepSizeText("6"))
        await s.runEffects()
        s.receive(CalculatorFeature.Action.prism.stepSizeResolved) { pair, state in
            #expect(pair.0 == 0.25)
            state.stepSize = 0.25
            state.stepSizeText = "6"
        }
    }

    /// The report and the chart count in hours: a row a day apart reads 24 h apart.
    @Test func resultsReadInTheFieldsUnit() {
        var state = CalculatorFeature.State(document: pharmacology)
        state.stepSize = 1
        state.results = [[1, 0], [0.5, 0.5]]
        let vs = CalculatorFeature.mapState(env)(state)
        #expect(vs.reportRows.map(\.time) == [0, 24])
        #expect(vs.series.first?.points.map(\.time) == [0, 24])
    }

    // .setStepSize/.setTolerance only produce an effect (clamping + formatting happen via
    // the environment) — the actual mutation lands via the .stepSizeResolved/
    // .toleranceResolved they emit, so these need runEffects()/receive(), not a bare
    // dispatch(_:source:) read immediately after (which never runs pending effects).

    @Test func setStepSizeWithValidValueUpdatesDirectly() async {
        let s = store()
        s.dispatch(.setStepSize(0.5)) { _ in }
        await s.runEffects()
        s.receive(CalculatorFeature.Action.prism.stepSizeResolved) { pair, state in
            state.stepSize = pair.0
            state.stepSizeText = pair.1
        }
        #expect(s.state.stepSize == 0.5)
    }

    @Test func setStepSizeBelowMinimumClampsTo0_001() async {
        let s = store()
        s.dispatch(.setStepSize(0.0)) { _ in }
        await s.runEffects()
        s.receive(CalculatorFeature.Action.prism.stepSizeResolved) { pair, state in
            state.stepSize = pair.0
            state.stepSizeText = pair.1
        }
        #expect(s.state.stepSize == 0.001)
    }

    @Test func setToleranceWithValidValue() async {
        let s = store(initial: rk45State)
        s.dispatch(.setTolerance(1e-8)) { _ in }
        await s.runEffects()
        s.receive(CalculatorFeature.Action.prism.toleranceResolved) { pair, state in
            state.solver = .rungeKutta45(tolerance: pair.0, budget: .automatic)
            state.toleranceText = pair.1
        }
        #expect(s.state.solver == .rungeKutta45(tolerance: 1e-8, budget: .automatic))
        #expect(s.state.toleranceText == "1e-8")
    }

    @Test func setToleranceBelowMinimumClampsTo1e_14() async {
        let s = store(initial: rk45State)
        s.dispatch(.setTolerance(1e-20)) { _ in }
        await s.runEffects()
        s.receive(CalculatorFeature.Action.prism.toleranceResolved) { pair, state in
            state.solver = .rungeKutta45(tolerance: pair.0, budget: .automatic)
            state.toleranceText = pair.1
        }
        #expect(s.state.solver == .rungeKutta45(tolerance: 1e-14, budget: .automatic))
    }

    @Test func setToleranceAboveMaximumClampsTo1e_2() async {
        let s = store(initial: rk45State)
        s.dispatch(.setTolerance(1.0)) { _ in }
        await s.runEffects()
        s.receive(CalculatorFeature.Action.prism.toleranceResolved) { pair, state in
            state.solver = .rungeKutta45(tolerance: pair.0, budget: .automatic)
            state.toleranceText = pair.1
        }
        #expect(s.state.solver == .rungeKutta45(tolerance: 1e-2, budget: .automatic))
        #expect(s.state.toleranceText == "1e-2")
    }

    // MARK: - Log scale toggles

    @Test func setLogXFalse() {
        store().dispatch(.setLogX(false)) { $0.logX = false }
    }

    @Test func setLogXTrueNoChange() {
        store().dispatch(.setLogX(true)) { $0.logX = true }
    }

    @Test func setLogYFalse() {
        store().dispatch(.setLogY(false)) { $0.logY = false }
    }

    // MARK: - Series visibility

    @Test func toggleSeriesAddsIdWhenAbsent() {
        store().dispatch(.toggleSeries("plasma")) { $0.visibleSeriesIds.insert("plasma") }
    }

    @Test func toggleSeriesRemovesIdWhenPresent() {
        var initial = CalculatorFeature.initialState(with: ())
        initial.visibleSeriesIds = ["plasma", "thyroid"]
        store(initial: initial).dispatch(.toggleSeries("plasma")) {
            $0.visibleSeriesIds.remove("plasma")
        }
    }

    @Test func toggleSeriesRoundTrip() {
        let s = store()
        s.dispatch(.toggleSeries("A")) { $0.visibleSeriesIds = ["A"] }
        s.dispatch(.toggleSeries("A")) { $0.visibleSeriesIds = [] }
    }

    // MARK: - View / panel toggles

    @Test func setActiveViewToReport() {
        store().dispatch(.setActiveView(.report)) { $0.activeView = .report }
    }

    @Test func setActiveViewBackToChart() {
        var initial = CalculatorFeature.initialState(with: ())
        initial.activeView = .report
        store(initial: initial).dispatch(.setActiveView(.chart)) { $0.activeView = .chart }
    }

    @Test func toggleParamPanelHidesIt() {
        store().dispatch(.toggleParamPanel) { $0.isParamPanelVisible = false }
    }

    @Test func toggleParamPanelTwiceRestores() {
        let s = store()
        s.dispatch(.toggleParamPanel) { $0.isParamPanelVisible = false }
        s.dispatch(.toggleParamPanel) { $0.isParamPanelVisible = true }
    }
}

// MARK: - mapState tests

@Suite("CalculatorFeature mapState")
@MainActor
struct CalculatorFeatureMapStateTests {

    @Test func emptyResultsProducesEmptySeriesAndReportRows() {
        let state = CalculatorFeature.initialState(with: ())
        let vs = CalculatorFeature.mapState(.alwaysFails)(state)
        #expect(vs.series.isEmpty)
        #expect(vs.reportRows.isEmpty)
    }

    @Test func documentNameAndHalfLifeForwardedCorrectly() {
        var state = CalculatorFeature.initialState(with: ())
        state.document = .validation
        let vs = CalculatorFeature.mapState(.alwaysFails)(state)
        #expect(vs.documentName == ModelDocument.validation.name)
        #expect(vs.halfLife == ModelDocument.validation.halfLife)
    }

    @Test func seriesCountMatchesFollowedCompartments() {
        var state = CalculatorFeature.initialState(with: ())
        state.document = .validation
        // validation has A(follow), B(follow), C(follow) → 3 followed compartments
        state.results = Array(
            repeating: [1.0, 0.5, 0.0],
            count: 10
        )
        state.visibleSeriesIds = ["A", "B", "C"]
        let vs = CalculatorFeature.mapState(.alwaysFails)(state)
        #expect(vs.series.count == 3)
    }

    @Test func reportRowCountMatchesStepCount() {
        var state = CalculatorFeature.initialState(with: ())
        state.document = .validation
        state.results = [[1.0, 0.5, 0.0], [0.9, 0.45, 0.05], [0.8, 0.4, 0.1]]
        let vs = CalculatorFeature.mapState(.alwaysFails)(state)
        #expect(vs.reportRows.count == 3)
        #expect(vs.reportRows[0].id == 0)
        #expect(vs.reportRows[2].id == 2)
    }

    @Test func seriesVisibilityRespectsVisibleIds() {
        var state = CalculatorFeature.initialState(with: ())
        state.document = .validation
        state.results = [[1.0, 0.5, 0.0]]
        state.visibleSeriesIds = ["A"]  // Only A visible
        let vs = CalculatorFeature.mapState(.alwaysFails)(state)
        #expect(vs.series.first { $0.id == "A" }?.isVisible == true)
        #expect(vs.series.first { $0.id == "B" }?.isVisible == false)
    }

    @Test func emptyVisibleIdsShowsAllSeries() {
        var state = CalculatorFeature.initialState(with: ())
        state.document = .validation
        state.results = [[1.0, 0.5, 0.0]]
        state.visibleSeriesIds = []  // Empty → show all
        let vs = CalculatorFeature.mapState(.alwaysFails)(state)
        #expect(vs.series.allSatisfy { $0.isVisible })
    }

    @Test func parametersForwardedToViewState() {
        var state = CalculatorFeature.initialState(with: ())
        state.solver = .rungeKutta45(tolerance: 1e-8, budget: .automatic)
        state.finalDay = 365
        state.stepSize = 0.5;  state.stepSizeText  = "0.5"
        state.toleranceText = "1e-8"
        state.logX = false
        state.logY = false
        state.activeView = .report
        state.isParamPanelVisible = false
        let vs = CalculatorFeature.mapState(.alwaysFails)(state)
        #expect(vs.solver == .rungeKutta45(tolerance: 1e-8, budget: .automatic))
        #expect(vs.duration == 365)
        #expect(vs.stepSizeText  == "0.5")
        #expect(vs.toleranceText == "1e-8")
        #expect(vs.logX == false)
        #expect(vs.logY == false)
        #expect(vs.activeView == .report)
        #expect(vs.isParamPanelVisible == false)
    }
}

// MARK: - mapAction tests

@Suite("CalculatorFeature mapAction")
struct CalculatorFeatureMapActionTests {

    @Test func allViewActionsMapWithoutCrash() {
        let viewActions: [CalculatorFeature.ViewAction] = [
            .calculate,
            .selectVariant(nil),
            .selectVariant("Type F"),
            .setSolver(.birchall(composition: .perTime)),
            .setDuration(100),
            .setStepSize(0.5),
            .setTolerance(1e-8),
            .setLogX(false),
            .setLogY(true),
            .toggleSeries("plasma"),
            .setActiveView(.report),
            .setActiveView(.chart),
            .toggleParamPanel,
        ]
        // Mapping should compile and run cleanly — correctness covered by behavior tests.
        for va in viewActions {
            _ = CalculatorFeature.mapAction(.alwaysFails)(va)
        }
    }
}

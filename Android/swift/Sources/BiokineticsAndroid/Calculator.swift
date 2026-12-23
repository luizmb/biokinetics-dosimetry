import AppDomain
import CalculatorFeature
import Domain
import Foundation
import Localization

public struct CalculatorState: Sendable, Equatable {
    let state: CalculatorFeature.ViewState
    let localized: Localizer

    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.state == rhs.state }

    public var documentName: String { state.documentName }
    public var isCompact: Bool { state.isCompact }
    /// "chart", "report" or "parameters".
    public var page: String { state.activeView.rawValue }
    public var isParameterPanelOpen: Bool { state.isParamPanelVisible }

    // MARK: Parameters

    public var variants: [String] { state.variants }
    public var selectedVariant: String? { state.selectedVariant }
    /// "birchall", "rk4" or "rk45".
    public var solver: String {
        switch state.solver {
        case .birchall: "birchall"
        case .rungeKutta4: "rk4"
        case .rungeKutta45: "rk45"
        }
    }
    public var isSemigroup: Bool { state.solver == .birchall(composition: .semigroup) }
    public var isBudgetManual: Bool {
        if case .rungeKutta45(_, .manual) = state.solver { true } else { false }
    }
    /// The field's time unit, for the labels that name it.
    public var timeUnit: String { state.words.time }
    public var duration: Int { state.duration }
    public var durationText: String { state.durationText }
    /// `step` as it is read out.
    public func durationStepText(_ step: Int) -> String { state.durationStepTexts[step] ?? "" }
    public var reportEveryText: String { state.stepSizeText }
    public var integrationStepText: String { state.integrationStepText }
    public var integrationStepHint: String? { state.integrationStepHint.map(localized) }
    public var isIntegrationStepUnstable: Bool { state.integrationStepIsUnstable }
    public var toleranceText: String { state.toleranceText }
    public var manualStepsText: String { state.manualStepsText }
    public var stepBudgetHint: String? { state.stepBudgetHint.map(localized) }
    public var stepBudgetWarning: String? { state.stepBudgetWarning.map(localized) }

    // MARK: Calculating

    public var calculateText: String { localized(state.calculateButtonTitle) }
    public var isReadyToCalculate: Bool { !state.validationIssues.contains { $0.severity == .error } && !state.integrationStepIsUnstable }
    public var isCalculating: Bool { state.isCalculating }
    /// How long it will take, and after it what would be quicker when something would.
    public var estimateText: String? {
        state.durationWarningMessage.map { [$0, state.fasterChoiceHint].compactMap(\.self).map(localized).joined(separator: ". ") }
    }
    /// "neutral", "warning" or "error".
    public var estimateTone: String {
        switch state.durationWarning {
        case .none, .brief: "neutral"
        case .slow: "warning"
        case .veryLong: "error"
        }
    }

    // MARK: Results

    public var issues: [Issue] { zip(state.validationIssues, state.validationIssueTexts).map { Issue($0, localized($1)) } }
    public var error: String? { state.error.map(localized) }
    public var remedies: [Remedy] { state.remedies.map { Remedy(remedy: $0, title: localized($0.resource)) } }
    public var isLogX: Bool { state.logX }
    public var isLogY: Bool { state.logY }
    public var logXText: String { localized(state.logXLabel) }
    public var logYText: String { localized(state.logYLabel) }
    public var series: [ChartSeries] { state.series.map { ChartSeries(series: $0, isLogX: state.logX, isLogY: state.logY) } }
    public var xTicks: [ChartTick] { state.xTicks.map { ChartTick(value: $0.value, label: "\($0.label) \(localized(L.Resource.domain(state.units.time.symbol)))") } }
    public var yTicks: [ChartTick] { state.yTicks.map { ChartTick(value: $0.value, label: $0.label) } }
    /// Where the chart ends, on its own axis.
    public var chartEnd: Double { onAxis(Double(state.duration), isLog: state.logX) }
    /// Where a stopped run's results end, on the chart's axis.
    public var chartStop: Double? { state.stoppedAt.map { onAxis($0, isLog: state.logX) } }
    public var chartStopText: String? { state.stoppedLabel.map(localized) }

    // The table: asked for a row at a time, as rows come into view.
    public var compartmentNames: [String] { state.compartmentNames }
    public var reportRowCount: Int { state.reportRows.count }
    public func reportTime(_ row: Int) -> String { state.reportRows[row].timeText }
    public func reportValues(_ row: Int) -> [String] { state.reportRows[row].valueTexts }

    // MARK: Sharing

    public var isExportable: Bool { state.csvExportInput != nil }
    public var exportName: String { state.documentName + (state.csvExportInput?.note == nil ? "" : " (partial)") }
    /// The results as a CSV file; empty when a name can't be written in one.
    public func csv() -> [UInt8] {
        state.csvExportInput.flatMap { input -> Data? in if case .success(let data) = input.csv { data } else { nil } }.map(Array.init) ?? []
    }
    public func report() -> PrintedReport? { state.pdfExportInput.map { PrintedReport(input: $0, localized: localized) } }
}

private func onAxis(_ value: Double, isLog: Bool) -> Double {
    isLog ? log10(value > 0 ? value : 0.1) : value
}

public struct ChartSeries: Sendable, Equatable {
    let series: CalculatorFeature.Series
    let isLogX: Bool
    let isLogY: Bool

    public var id: String { series.id }
    public var name: String { series.name }
    public var hue: Double { series.tint.hue }
    public var isVisible: Bool { series.isVisible }
    /// The curve, x then y for each point, on the chart's axes. On a log axis a value below the solvers' own error is
    /// zero, drawn on the floor.
    public func points() -> [Double] {
        series.points
            .map { (x: onAxis($0.time, isLog: isLogX), y: isLogY ? log10(max($0.value, 1e-10)) : $0.value) }
            .filter { $0.x.isFinite && $0.y.isFinite }
            .flatMap { [$0.x, $0.y] }
    }
}

public struct ChartTick: Sendable, Equatable {
    public let value: Double
    public let label: String
}

/// Something wrong with a model, in words.
public struct Issue: Sendable, Equatable {
    public let text: String
    /// "error", "warning" or "info".
    public let severity: String
    /// What it is about: "intake", "fraction", "tracked", "half_life", "orphan", "dangling" or "zero_rate".
    public let kind: String

    init(_ issue: CompartmentalModel.ValidationIssue, _ text: String) {
        self.text = text
        severity = switch issue.severity {
        case .error: "error"
        case .warning: "warning"
        case .info: "info"
        }
        kind = switch issue {
        case .noIntakeCompartment: "intake"
        case .intakeFractionExceedsOne: "fraction"
        case .noTrackedCompartment: "tracked"
        case .missingHalfLife: "half_life"
        case .orphanedCompartment: "orphan"
        case .danglingConnectionEndpoint: "dangling"
        case .zeroRateConnection: "zero_rate"
        }
    }
}

/// A one-tap way out of a failed run.
public struct Remedy: Sendable, Equatable {
    let remedy: CalculatorFeature.Remedy
    public let title: String
}

private extension CalculatorFeature.Remedy {
    var resource: LocalizedStringResource {
        switch self {
        case .useAutomaticBudget: L.Resource.Calc.useAutomaticBudget
        case .useBirchall: L.Resource.Calc.switchToBirchall
        }
    }
}

/// The results as the PDF prints them: every text ready, for Android to lay out.
public struct PrintedReport: Sendable {
    let input: PDFExportInput
    let localized: Localizer

    public var title: String { input.documentName }
    public var subtitle: String { localized(L.Resource.Report.trackedCompartments(localized(L.Resource.domain(input.lingo.fieldName)), input.compartmentNames.count)) }
    public var note: String? { input.note }
    public var headers: [String] { [localized(L.Resource.Common.time(localized(L.Resource.domain(input.units.time.symbol))))] + input.compartmentNames }
    public var rowCount: Int { input.rows.count }
    public func row(_ index: Int) -> [String] {
        [String(format: "%.4g", input.rows[index].time)] + input.rows[index].values.map { String(format: "%.3e", $0) }
    }
    public func moreRows(_ count: Int) -> String { localized(L.Resource.Report.moreRows(count)) }
    public var footer: String { localized(L.Resource.Report.generatedBy) }
}

public struct CalculatorAction: Sendable {
    let action: CalculatorFeature.ViewAction

    public static func calculate() -> CalculatorAction { .init(action: .calculate) }
    /// No variant is the base model.
    public static func selectVariant(_ variant: String?) -> CalculatorAction { .init(action: .selectVariant(variant)) }
    public static func useBirchall(_ isSemigroup: Bool) -> CalculatorAction {
        .init(action: .setSolver(.birchall(composition: isSemigroup ? .semigroup : .perTime)))
    }
    public static func useRungeKutta4() -> CalculatorAction { .init(action: .setSolver(.rungeKutta4(stepSize: 0.01))) }
    public static func useRungeKutta45() -> CalculatorAction { .init(action: .setSolver(.rungeKutta45(tolerance: 1e-13, budget: .automatic))) }
    public static func setDuration(_ duration: Int) -> CalculatorAction { .init(action: .setDuration(duration)) }
    public static func typeReportEvery(_ text: String) -> CalculatorAction { .init(action: .setStepSizeText(text)) }
    public static func typeIntegrationStep(_ text: String) -> CalculatorAction { .init(action: .setIntegrationStepText(text)) }
    public static func typeTolerance(_ text: String) -> CalculatorAction { .init(action: .setToleranceText(text)) }
    public static func typeManualSteps(_ text: String) -> CalculatorAction { .init(action: .setManualStepsText(text)) }
    public static func endReportEvery() -> CalculatorAction { .init(action: .commitField(.reportEvery)) }
    public static func endIntegrationStep() -> CalculatorAction { .init(action: .commitField(.integrationStep)) }
    public static func endTolerance() -> CalculatorAction { .init(action: .commitField(.tolerance)) }
    public static func endManualSteps() -> CalculatorAction { .init(action: .commitField(.manualSteps)) }
    public static func useAutomaticBudget() -> CalculatorAction { .init(action: .setStepBudget(.automatic)) }
    /// A budget of one's own, starting from the one `state` works out.
    public static func useManualBudget(_ state: CalculatorState) -> CalculatorAction {
        .init(action: .setStepBudget(.manual(stepsPerDay: state.state.automaticStepsPerDay)))
    }
    public static func apply(_ remedy: Remedy) -> CalculatorAction { .init(action: .applyRemedy(remedy.remedy)) }
    public static func setLogX(_ isLog: Bool) -> CalculatorAction { .init(action: .setLogX(isLog)) }
    public static func setLogY(_ isLog: Bool) -> CalculatorAction { .init(action: .setLogY(isLog)) }
    public static func toggleSeries(_ id: String) -> CalculatorAction { .init(action: .toggleSeries(id)) }
    /// "chart", "report" or "parameters".
    public static func showPage(_ page: String) -> CalculatorAction { .init(action: .setActiveView(CalculatorFeature.CalcView(rawValue: page) ?? .chart)) }
    public static func toggleParameterPanel() -> CalculatorAction { .init(action: .toggleParamPanel) }
}

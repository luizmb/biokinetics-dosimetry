#if canImport(SwiftUI)
import AppDomain
import Domain
import SwiftUI
import Localization
import Vitral

// MARK: - Derived helpers used internally

private extension Array where Element == CompartmentalModel.ValidationIssue {
    var hasErrors: Bool { contains { $0.severity == .error } }
}

// MARK: - Parameter field bindings
// Created in the @BoundTo container; pure views consume them directly.

struct ParameterBindings {
    var duration:             Binding<Int>
    var stepSizeText:         Binding<String>             // days between reported rows
    var integrationStepText:  Binding<String>             // RK4's h
    var toleranceText:        Binding<String>
    var stepBudget:           Binding<StepBudget>?        // non-nil only when RK45 is selected
    var selectedVariant:      Binding<String?>           // nil = base model
    var birchallComposition:  Binding<BirchallComposition>?  // non-nil only when Birchall is selected
    var manualStepsText:      Binding<String>
    var onCommitField:        (CalculatorFeature.ParameterField) -> Void
}

/// What the model allows the explicit solvers, worded for the fields they sit under.
struct SolverHints: Equatable {
    var integrationStepHint: LocalizedStringResource?
    var integrationStepIsUnstable = false
    var stepBudgetHint: LocalizedStringResource?
    var stepBudgetWarning: LocalizedStringResource?
    var automaticStepsPerDay = 0
}

private enum BudgetMode: Hashable, Sendable { case automatic, manual }

// MARK: - ParameterContent (pure)

struct ParameterContent: View {
    // Bidirectional bindings for all editable parameter fields.
    var paramBindings: ParameterBindings

    // Read-only display state.
    let units: WorkingUnits
    let words: FieldWords
    let variants:     [String]
    let solver:       SolverMethod
    let isCalculating: Bool
    let validationIssues: [CompartmentalModel.ValidationIssue]
    let calculateButtonTitle: LocalizedStringResource
    let durationWarningMessage: LocalizedStringResource?
    let fasterChoiceHint: LocalizedStringResource?
    let durationWarningTone: BannerStyle
    var hints = SolverHints()
    var showCalculateButton: Bool = true

    // One-way callbacks for actions that involve more than a simple value swap.
    var onSetSolver:  (SolverMethod) -> Void   // sets method + resets associated params
    var onCalculate:  () -> Void
    /// The screen's appearance, and the final day and its steps as they read, from the view state.
    let colorScheme: ColorScheme
    let durationText: String
    let durationStepTexts: [Int: String]


    private let algorithms: [(name: String, method: SolverMethod)] = [
        ("Birchall",       .birchall(composition: .perTime)),
        ("Runge-Kutta 4",  .rungeKutta4(stepSize: 0.01)),
        ("Runge-Kutta 45", .rungeKutta45(tolerance: 1e-13, budget: .automatic)),
    ]

    var body: some View {
        ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // The panel's title, so it doesn't read as one more section heading over "Method".
                    Text(L.Calc.parameters)
                        .font(TypeToken.title)
                        .foregroundStyle(.ink)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, 18)
                        .padding(.bottom, Space.medium)
                        .padding(.horizontal, 18)

                    if !variants.isEmpty {
                        SectionLabel(L.Calc.variant).padding(.horizontal, 18)
                        RadioList(
                            selection: paramBindings.selectedVariant,
                            options: ([nil as String?] + variants.map(Optional.some)).map { key in
                                ChoiceOption(key, title: key.map { LocalizedStringKey($0) } ?? L.Editor.baseModel)
                            }
                        )
                        .padding(.horizontal, 18)
                        .padding(.bottom, 18)
                    }

                    SectionLabel(L.Calc.method).padding(.horizontal, 18)
                    RadioList(
                        selection: Binding(
                            get: { solverKey(for: solver) },
                            set: { key in
                                if let method = algorithms.first(where: { solverKey(for: $0.method) == key })?.method {
                                    onSetSolver(method)
                                }
                            }
                        ),
                        options: algorithms.map { ChoiceOption(solverKey(for: $0.method), title: LocalizedStringKey($0.name)) }
                    )
                    .padding(.horizontal, 18)
                    .padding(.bottom, 18)

                    if let compBinding = paramBindings.birchallComposition {
                        SectionLabel(L.Calc.composition).padding(.horizontal, 18)
                        RadioList(
                            selection: compBinding,
                            options: [
                                ChoiceOption(BirchallComposition.perTime, title: L.Calc.perTime, detail: Text(L.Calc.exact)),
                                ChoiceOption(BirchallComposition.semigroup, title: L.Calc.semigroup, detail: Text(L.Calc.fast)),
                            ]
                        )
                        .padding(.horizontal, 18)
                        .padding(.bottom, 18)
                    }

                    SectionLabel(L.Calc.duration(words.time)).padding(.horizontal, 18)
                    StepperJump(
                        value: paramBindings.duration,
                        coarse: 20,
                        format: { [durationText] _ in Text(verbatim: durationText) },
                        decreaseLabel: { [durationStepTexts, unit = words.time] in
                            Text(L.Calc.minus(durationStepTexts[$0] ?? "", unit))
                        },
                        increaseLabel: { [durationStepTexts, unit = words.time] in
                            Text(L.Calc.plus(durationStepTexts[$0] ?? "", unit))
                        }
                    )
                    .padding(.horizontal, 18)
                    .padding(.bottom, 18)

                    SectionLabel(L.Calc.reportEvery(words.time)).padding(.horizontal, 18)
                    FieldText("", text: paramBindings.stepSizeText, keyboard: .decimal, isMonospaced: true) { paramBindings.onCommitField(.reportEvery) }
                        .padding(.horizontal, 18)
                        .padding(.bottom, 18)

                    if case .rungeKutta4 = solver {
                        SectionLabel(L.Calc.integrationStep(words.time)).padding(.horizontal, 18)
                        FieldText("", text: paramBindings.integrationStepText, keyboard: .decimal, isMonospaced: true) { paramBindings.onCommitField(.integrationStep) }
                            .padding(.horizontal, 18)
                        fieldNote(hints.integrationStepHint, tone: hints.integrationStepIsUnstable ? .red : nil)
                    }

                    if case .rungeKutta45 = solver {
                        SectionLabel(L.Calc.tolerance).padding(.horizontal, 18)
                        FieldText("", text: paramBindings.toleranceText, keyboard: .scientific, isMonospaced: true) { paramBindings.onCommitField(.tolerance) }
                            .padding(.horizontal, 18)
                            .padding(.bottom, 18)
                    }

                    if let budget = paramBindings.stepBudget {
                        SectionLabel(L.Calc.stepBudget).padding(.horizontal, 18)
                        SegmentedControlGlass(
                            selection: Binding(
                                get: { if case .manual = budget.wrappedValue { BudgetMode.manual } else { .automatic } },
                                set: { mode in
                                    budget.wrappedValue = mode == .manual ? .manual(stepsPerDay: hints.automaticStepsPerDay) : .automatic
                                }
                            ),
                            options: [ChoiceOption(BudgetMode.automatic, title: L.Common.automatic), ChoiceOption(BudgetMode.manual, title: L.Common.manual)]
                        )
                        .padding(.horizontal, 18)
                        if case .manual = budget.wrappedValue {
                            SectionLabel(L.Calc.maxSteps(words.time)).padding(.horizontal, 18).padding(.top, 12)
                            FieldText("", text: paramBindings.manualStepsText, keyboard: .integer, isMonospaced: true) { paramBindings.onCommitField(.manualSteps) }
                                .padding(.horizontal, 18)
                        }
                        fieldNote(hints.stepBudgetWarning ?? hints.stepBudgetHint, tone: hints.stepBudgetWarning == nil ? nil : .orange)
                    }
                }
                .padding(.bottom, 8)
            }
        // Calculate floats on the list as a bar, the list scrolling under it with a soft fade:
        // below the scroll view it was a solid strip of the panel's background.
        .overlay { if showCalculateButton { EdgeFade(.bottom) } }
        .safeAreaBar(edge: .bottom) {
            if showCalculateButton {
                VStack(spacing: 10) {
                    if let msg = durationWarningMessage {
                        Banner(estimateText(msg, fasterChoiceHint), style: durationWarningTone)
                    }
                    ButtonPrimary(
                        Text(calculateButtonTitle),
                        icon: Image(systemName: "play.fill"),
                        size: .large,
                        fillsWidth: true,
                        isBusy: isCalculating,
                        action: onCalculate
                    )
                    .disabled(validationIssues.hasErrors || hints.integrationStepIsUnstable)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 18)
            }
        }
        .background(Color.platformGroupedBackground)
    }

    // MARK: - Helpers

    /// A line under a field: what the model allows, or a warning in `tone`.
    @ViewBuilder
    private func fieldNote(_ text: LocalizedStringResource?, tone: Color?) -> some View {
        if let text {
            Text(text)
                .font(.footnote)
                .foregroundStyle(tone ?? Color(.inkMuted, scheme: colorScheme))
                .padding(.horizontal, 22)
                .padding(.top, 6)
                .padding(.bottom, 18)
        } else {
            Color.clear.frame(height: 18)
        }
    }

    private func solverKey(for method: SolverMethod) -> String {
        switch method {
        case .birchall:    "birchall"
        case .rungeKutta4: "rk4"
        case .rungeKutta45:"rk45"
        }
    }

}

// MARK: - ReportContent (pure — unchanged)

struct ReportContent: View {
    let reportRows: [CalculatorFeature.ReportRow]
    let compartmentNames: [String]
    let words: FieldWords
    let isCompact: Bool

    /// Room for a value on one line, a three-digit exponent included.
    private static let dataColumn: CGFloat = 136

    var body: some View {
        if reportRows.isEmpty {
            VStack(spacing: 16) {
                Image(systemName: "tablecells")
                    .font(.system(size: 48)).foregroundStyle(.inkFaint)
                Text(L.Calc.runToSeeReport)
                    .font(.callout).foregroundStyle(.inkMuted)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            // A table, not one block scrolled both ways: rows scroll vertically under a pinned
            // header and are built as they come into view; the columns that don't fit scroll
            // sideways, header and rows together.
            ScrollView(.horizontal) {
                // Nested rather than one two-way scroll view: each swipe moves one way. The inner
                // view's indicator would sit at the content's edge, not the screen's (it floated
                // mid-table once scrolled sideways), so it's hidden.
                ScrollView(.vertical) {
                    LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                        Section {
                            ForEach(reportRows) { row in
                                HStack(spacing: 0) {
                                    timeCell(row.timeText)
                                    ForEach(Array(row.valueTexts.enumerated()), id: \.0) { _, text in
                                        dataCell(text)
                                    }
                                }
                                Hairline()
                            }
                        } header: {
                            VStack(spacing: 0) {
                                HStack(spacing: 0) {
                                    timeHeaderCell(L.Common.time(words.time))
                                    ForEach(Array(compartmentNames.enumerated()), id: \.0) { _, name in headerCell(name) }
                                }
                                Hairline()
                            }
                            .background(.bar)
                        }
                    }
                    .padding(.bottom, 90)
                }
                .scrollIndicators(.hidden)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .overlay { EdgeFade(.bottom) }
            .font(TypeToken.codeSmall)
        }
    }

    private func timeHeaderCell(_ text: LocalizedStringKey) -> some View {
        Text(text).font(TypeToken.sectionLabel).lineLimit(1)
            .frame(width: 64, alignment: .trailing)
            .padding(.horizontal, 8).padding(.vertical, 6)
    }
    private func timeCell(_ text: String) -> some View {
        Text(text)
            .frame(width: 64, alignment: .trailing)
            .padding(.horizontal, 8).padding(.vertical, 4)
    }
    private func headerCell(_ text: String) -> some View {
        Text(text).font(TypeToken.sectionLabel).lineLimit(1)
            .frame(width: Self.dataColumn, alignment: .trailing)
            .padding(.horizontal, 8).padding(.vertical, 6)
    }
    private func dataCell(_ text: String) -> some View {
        Text(text).foregroundStyle(.inkMuted).lineLimit(1)
            .frame(width: Self.dataColumn, alignment: .trailing)
            .padding(.horizontal, 8).padding(.vertical, 4)
    }
}
#endif

import AppDomain
import CalculatorFeature
import Domain
import Foundation
import Solver
import Testing

extension SnapshotTests {
    @Suite("Calculator") @MainActor
    struct Calculator {
        /// `solve` is never actually called since all snapshot tests pre-seed `State.results` directly.
        private let env: CalculatorFeature.Environment = .alwaysFails

        // MARK: - Baseline states

        @Test func snapshotIdleState() async throws {
            let feature = TestFeature<CalculatorFeature>(initial: CalculatorFeature.initialState(with: ()), environment: env)
            try await snap(feature, named: "idle")
        }

        @Test func snapshotWithDocument() async throws {
            var initial = CalculatorFeature.initialState(with: ())
            initial.document = .validation
            let feature = TestFeature<CalculatorFeature>(initial: initial, environment: env)
            try await snap(feature, named: "loaded-validation")
        }

        @Test func snapshotAfterCalculate() async throws {
            var initial = CalculatorFeature.initialState(with: ())
            initial.document = .validation
            initial.results = (0..<201).map { step -> [Double] in
                let t = Double(step)
                return [exp(-0.05 * t), max(0.0, exp(-0.08 * t) - 0.1), max(0.0, exp(-0.11 * t) - 0.2)]
            }
            initial.activeView = .chart
            let feature = TestFeature<CalculatorFeature>(initial: initial, environment: env)
            try await snap(feature, named: "chart-results")
        }

        @Test func snapshotReportTab() async throws {
            var initial = CalculatorFeature.initialState(with: ())
            initial.document = .validation
            initial.activeView = .report
            initial.results = Array(repeating: [1.0, 0.5, 0.0], count: 5)
            let feature = TestFeature<CalculatorFeature>(initial: initial, environment: env)
            try await snap(feature, named: "report-results")
        }

        @Test func snapshotParamPanelHidden() async throws {
            var initial = CalculatorFeature.initialState(with: ())
            initial.isParamPanelVisible = false
            let feature = TestFeature<CalculatorFeature>(initial: initial, environment: env)
            try await snap(feature, named: "param-panel-hidden", on: [.iPad])
        }

        // MARK: - Calculation states

        @Test func snapshotCalculating() async throws {
            var initial = CalculatorFeature.initialState(with: ())
            initial.document = .validation
            initial.isCalculating = true
            initial.activeView = .chart
            let feature = TestFeature<CalculatorFeature>(initial: initial, environment: env)
            try await snap(feature, named: "calculating")
        }

        @Test func snapshotError() async throws {
            var initial = CalculatorFeature.initialState(with: ())
            initial.document = .validation
            initial.error = "Solver diverged: matrix is singular"
            initial.activeView = .chart
            let feature = TestFeature<CalculatorFeature>(initial: initial, environment: env)
            try await snap(feature, named: "error-state")
        }

        /// A run that stopped at day 41 of 200: its valid part, a marker where it stopped, the rest
        /// greyed out, and the reason and fixes above the chart.
        @Test func snapshotPartialResults() async throws {
            let rows = try await Solver.solve(
                plan: BiokineticsSimulationPlan(step: 1, final: 200, solver: .birchall(composition: .perTime)),
                model: ModelDocument.validation.model
            ).run().get()
            let partial = Array(rows.prefix(42))
            var initial = CalculatorFeature.initialState(with: ())
            initial.document = .validation
            initial.solver = .rungeKutta45(tolerance: 1e-13, budget: .manual(stepsPerDay: 5))
            initial.manualStepsText = "5"
            initial.activeView = .chart
            initial.results = partial
            initial.solveFailure = .stepBudgetExhausted(reachedDay: 41.3, finalDay: 200, steps: 3_000, partial: partial)
            let feature = TestFeature<CalculatorFeature>(initial: initial, environment: env)
            try await snap(feature, named: "partial-results")
        }

        /// A run that stopped: the reason, worded as advice, and the fixes as buttons.
        @Test func snapshotSolveFailure() async throws {
            var initial = CalculatorFeature.initialState(with: ())
            initial.document = .validation
            initial.solver = .rungeKutta45(tolerance: 1e-13, budget: .manual(stepsPerDay: 5))
            initial.manualStepsText = "5"
            initial.activeView = .chart
            initial.solveFailure = .stepBudgetExhausted(reachedDay: 41.3, finalDay: 200, steps: 3_000, partial: [])
            let feature = TestFeature<CalculatorFeature>(initial: initial, environment: env)
            try await snap(feature, named: "solve-failure")
        }

        // MARK: - Solver variants (ParameterPanel layout changes per solver)

        @Test func snapshotSolverRK4() async throws {
            var initial = CalculatorFeature.initialState(with: ())
            initial.document = .validation
            initial.solver = .rungeKutta4(stepSize: 0.5)
            let feature = TestFeature<CalculatorFeature>(initial: initial, environment: env)
            try await snap(feature, named: "solver-rk4")
        }

        @Test func snapshotSolverRK45() async throws {
            var initial = CalculatorFeature.initialState(with: ())
            initial.document = .validation
            initial.solver = .rungeKutta45(tolerance: 1e-8, budget: .automatic)
            let feature = TestFeature<CalculatorFeature>(initial: initial, environment: env)
            try await snap(feature, named: "solver-rk45")
        }

        @Test func snapshotSolverBirchallSemigroup() async throws {
            var initial = CalculatorFeature.initialState(with: ())
            initial.document = .validation
            initial.solver = .birchall(composition: .semigroup)
            let feature = TestFeature<CalculatorFeature>(initial: initial, environment: env)
            try await snap(feature, named: "solver-birchall-semigroup")
        }

        // MARK: - Chart variants

        @Test func snapshotLogLinear() async throws {
            var initial = CalculatorFeature.initialState(with: ())
            initial.document = .validation
            initial.logX = false
            initial.logY = false
            initial.results = (0..<201).map { step -> [Double] in
                let t = Double(step)
                return [exp(-0.05 * t), max(0.0, exp(-0.08 * t) - 0.1), max(0.0, exp(-0.11 * t) - 0.2)]
            }
            initial.activeView = .chart
            let feature = TestFeature<CalculatorFeature>(initial: initial, environment: env)
            try await snap(feature, named: "log-linear")
        }

        @Test func snapshotSeriesFiltered() async throws {
            var initial = CalculatorFeature.initialState(with: ())
            initial.document = .validation
            initial.results = (0..<201).map { step -> [Double] in
                let t = Double(step)
                return [exp(-0.05 * t), max(0.0, exp(-0.08 * t) - 0.1), max(0.0, exp(-0.11 * t) - 0.2)]
            }
            initial.visibleSeriesIds = ["A"]
            initial.activeView = .chart
            let feature = TestFeature<CalculatorFeature>(initial: initial, environment: env)
            try await snap(feature, named: "series-filtered")
        }

        @Test func snapshotReportEmpty() async throws {
            var initial = CalculatorFeature.initialState(with: ())
            initial.document = .validation
            initial.activeView = .report
            let feature = TestFeature<CalculatorFeature>(initial: initial, environment: env)
            try await snap(feature, named: "report-empty")
        }

        // MARK: - Duration warning banners
        // Calibrated to trigger each severity level via RK4 on iodo131 (n=9 compartments):
        //   brief    → h=0.1,  final=1000 → 4.64e-6 × 81 × 10_000  ≈  3.8 s
        //   slow     → h=0.01, final=1000 → 4.64e-6 × 81 × 100_000 ≈ 37.6 s
        //   veryLong → h=0.001,final=1000 → 4.64e-6 × 81 × 1_000_000 ≈ 376 s

        /// Validation with A → B at 10⁶/day: RK45 is held near h ≈ 3.3 / 10⁶ d, so its runs get long
        /// (estimates: 300 d ≈ 7 s, 1,000 d ≈ 23 s, 5,000 d ≈ 2 min).
        private var stiffValidation: ModelDocument {
            var doc = ModelDocument.validation
            doc.model = doc.model.with(connections: [
                CompartmentConnection(from: "A", to: "B", rate: 1e6),
                CompartmentConnection(from: "B", to: "C", rate: 0.2),
                CompartmentConnection(from: "C", to: "B", rate: 1.0)
            ])
            return doc
        }

        @Test func snapshotDurationBrief() async throws {
            var initial = CalculatorFeature.initialState(with: ())
            initial.document = stiffValidation
            initial.solver = .rungeKutta45(tolerance: 1e-13, budget: .automatic)
            initial.finalDay = 300
            let feature = TestFeature<CalculatorFeature>(initial: initial, environment: env)
            try await snap(feature, named: "duration-brief")
        }

        @Test func snapshotDurationSlow() async throws {
            var initial = CalculatorFeature.initialState(with: ())
            initial.document = stiffValidation
            initial.solver = .rungeKutta45(tolerance: 1e-13, budget: .automatic)
            initial.finalDay = 1_000
            let feature = TestFeature<CalculatorFeature>(initial: initial, environment: env)
            try await snap(feature, named: "duration-slow")
        }

        @Test func snapshotDurationVeryLong() async throws {
            var initial = CalculatorFeature.initialState(with: ())
            initial.document = stiffValidation
            initial.solver = .rungeKutta45(tolerance: 1e-13, budget: .automatic)
            initial.finalDay = 5_000
            let feature = TestFeature<CalculatorFeature>(initial: initial, environment: env)
            try await snap(feature, named: "duration-very-long")
        }

        // MARK: - Variant picker

        @Test func snapshotWithVariants() async throws {
            var initial = CalculatorFeature.initialState(with: ())
            initial.document = Self.docWithVariants
            let feature = TestFeature<CalculatorFeature>(initial: initial, environment: env)
            try await snap(feature, named: "with-variants")
        }

        @Test func snapshotWithVariantSelected() async throws {
            var initial = CalculatorFeature.initialState(with: ())
            initial.document = Self.docWithVariants
            initial.selectedVariant = "Type F"
            let feature = TestFeature<CalculatorFeature>(initial: initial, environment: env)
            try await snap(feature, named: "variant-selected")
        }

        // MARK: - Fixtures

        private static var docWithVariants: ModelDocument {
            let base = ModelDocument.validation
            let typeF = base.model
            let typeM = CompartmentalModel(
                nuclides: base.model.nuclides,
                compartments: base.model.compartments,
                connections: base.model.connections.map { c in
                    CompartmentConnection(from: c.from, to: c.to, rate: c.rate * 0.5)
                }
            )
            return ModelDocument(
                id: base.id,
                name: "Uranium (Variants)",
                model: base.model,
                variants: ["Type F": typeF, "Type M": typeM],
                visuals: base.visuals
            )
        }
    }
}

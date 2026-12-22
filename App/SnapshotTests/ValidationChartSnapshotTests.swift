import AppDomain
import CalculatorFeature
import Domain
import Foundation
import Solver
import Testing

extension SnapshotTests {
    @Suite("Validation chart") @MainActor
    struct ValidationChart {
        // MARK: - Model builder

        private func validationModel(halfLife: Double) -> ModelDocument {
            let nuclide = Nuclide(id: "n0", name: "Validation", halfLife: halfLife)
            let model = CompartmentalModel(
                nuclides: [nuclide],
                compartments: [
                    Compartment(id: "1", nuclideId: "n0", name: "A",
                                follow: true,  intake: true,  dispose: false, fraction: 1.0),
                    Compartment(id: "2", nuclideId: "n0", name: "B",
                                follow: true,  intake: false, dispose: false, fraction: 0),
                    Compartment(id: "3", nuclideId: "n0", name: "C",
                                follow: true,  intake: false, dispose: false, fraction: 0)
                ],
                connections: [
                    CompartmentConnection(from: "1", to: "2", rate: 0.1),
                    CompartmentConnection(from: "2", to: "3", rate: 0.2),
                    CompartmentConnection(from: "3", to: "2", rate: 0.05)
                ]
            )
            return ModelDocument(id: UUID(uuidString: "FFFFFFFF-0000-0000-0000-000000000001")!, name: "Validacao", model: model)
        }

        // MARK: - Tests

        /// Stable substance (halfLife = 0): material redistributes among compartments,
        /// total always ≈ 1.0.  C should dominate A+B at long times.
        ///
        /// Uses `.realBirchall` — results are verified to match the C# reference
        /// to within 1e-5 by `ValidationModelTests.testHalfLifeZero`.
        @Test func snapshotValidationChartHalfLifeZero() async throws {
            let doc = validationModel(halfLife: 0)
            var initial = CalculatorFeature.initialState(with: ())
            initial.document = doc
            initial.finalDay = 50
            initial.results = try await Solver.solve(
                plan: BiokineticsSimulationPlan(step: 1, final: 50, solver: .birchall(composition: .perTime)),
                model: doc.model
            ).run().get()
            initial.visibleSeriesIds = Set(doc.model.compartments.filter(\.follow).map(\.id))
            initial.activeView = .chart
            let feature = TestFeature<CalculatorFeature>(initial: initial, environment: .alwaysFails)
            try await snap(feature, named: "validation-hl0")
        }

        /// Radioactive decay (halfLife = 5 d): all compartments decline after peak,
        /// approaching zero by ~10 half-lives (50 d).
        ///
        /// Uses `.realBirchall` — results are verified to match the C# reference
        /// to within 1e-5 by `ValidationModelTests.testHalfLifeFiveDays`.
        @Test func snapshotValidationChartHalfLifeFive() async throws {
            let doc = validationModel(halfLife: 5)
            var initial = CalculatorFeature.initialState(with: ())
            initial.document = doc
            initial.finalDay = 50
            initial.results = try await Solver.solve(
                plan: BiokineticsSimulationPlan(step: 1, final: 50, solver: .birchall(composition: .perTime)),
                model: doc.model
            ).run().get()
            initial.visibleSeriesIds = Set(doc.model.compartments.filter(\.follow).map(\.id))
            initial.activeView = .chart
            let feature = TestFeature<CalculatorFeature>(initial: initial, environment: .alwaysFails)
            try await snap(feature, named: "validation-hl5")
        }
    }
}

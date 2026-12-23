import Domain
import Foundation
import Solver
import Testing

/// RK4's rows are at the times they say, whatever step it integrates with.
@Suite struct RungeKutta4StepTests {
    /// Halves every ten hours, slow enough for any of the steps; reported every hour for a day. Times are in days.
    private func remaining(step h: Double) async throws -> [Double] {
        let model = CompartmentalModel(
            nuclides: [Nuclide(id: "n", name: "N", halfLife: 10.0 / 24)],
            compartments: [Compartment(id: "a", nuclideId: "n", name: "A", follow: true, intake: true, dispose: false, fraction: 1)],
            connections: []
        )
        let plan = BiokineticsSimulationPlan(step: 1.0 / 24, final: 1, solver: .rungeKutta4(stepSize: h))
        return try await solve(plan: plan, model: model).run().get().map { $0[0] }
    }

    /// Steps that divide the hour, that don't, and one longer than it.
    @Test(arguments: [1.0 / 240, 0.01, 0.007, 0.03, 0.05])
    func rowsAreAtTheirTimes(step: Double) async throws {
        let rows = try await remaining(step: step)
        #expect(rows.count >= 25)
        for (hour, amount) in rows.enumerated() {
            let exact = pow(0.5, Double(hour) / 10)
            #expect(abs(amount - exact) < exact * 1e-6, "hour \(hour)")
        }
    }
}

import XCTest
import XMLCoder
import Domain
import Parser
import Solver

final class UraniumGoldenTests: XCTestCase {
    private struct Golden: Decodable {
        let intakeCompartmentId: String
        let fraction: Double
        let halfLife: Double
        let step: Double
        let final: Double
        let compartmentIds: [String]
        let times: [Int]
        let rows: [[Double]]
    }

    func testSwiftBirchallMatchesCSharpReference() async throws {
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["RUN_GOLDEN"] != nil,
            "Slow (~220s). Run with `RUN_GOLDEN=1 swift test` or generate a fresh fixture from ../ipen-validator first."
        )

        let goldenURL = try XCTUnwrap(Bundle.module.url(forResource: "uranium_birchall_golden", withExtension: "json"))
        let golden = try JSONDecoder().decode(Golden.self, from: Data(contentsOf: goldenURL))

        let xmlURL = try XCTUnwrap(Bundle.module.url(forResource: "Uranium", withExtension: "xml"))
        let xmlData = try Data(contentsOf: xmlURL)
        let loaded = try loadIpenXml(using: XmlDecoderFactory { XMLDecoder() })(xmlData).map { $0.toCompartmentalModel() }.get()

        XCTAssertEqual(loaded.compartments.map(\.id), golden.compartmentIds,
                       "Swift loader and C# loader must produce compartments in the same order")

        let modelWithHL = withHalfLife(golden.halfLife, in: loaded)
        let model = modelWithHL.updatingCompartment(id: golden.intakeCompartmentId) {
            $0.with(intake: true, fraction: golden.fraction)
        }
        let calculator = BiokineticsSimulationPlan(step: golden.step, final: golden.final)
        let swiftRows = try await solve(plan: calculator, model: model).run().get()

        XCTAssertEqual(swiftRows.count, golden.rows.count, "row count mismatch")

        let tolerance = 1e-12
        for (rowIndex, (swiftRow, goldenRow)) in zip(swiftRows, golden.rows).enumerated() {
            XCTAssertEqual(swiftRow.count, goldenRow.count, "row \(rowIndex) length mismatch")
            for (col, (swiftValue, goldenValue)) in zip(swiftRow, goldenRow).enumerated() {
                XCTAssertEqual(
                    swiftValue, goldenValue, accuracy: tolerance,
                    "row \(rowIndex) (t=\(golden.times[rowIndex])) compartment \(col) (\(golden.compartmentIds[col]))"
                )
            }
        }
    }

    // MARK: - Helpers

    private func withHalfLife(_ halfLife: Double, in model: CompartmentalModel) -> CompartmentalModel {
        guard let first = model.nuclides.first else {
            let n = Nuclide(id: "n0", name: "Imported", halfLife: halfLife)
            return model.with(nuclides: [n])
        }
        let updated = Nuclide(id: first.id, name: first.name, halfLife: halfLife)
        return model.with(nuclides: [updated] + Array(model.nuclides.dropFirst()))
    }
}

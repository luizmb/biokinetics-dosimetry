@testable import AppDomain
import FP
import Foundation
import Parser
import Testing

@Suite struct ResultExportTests {
    private func export(names: [String] = ["Plasma", "Tissue, soft"], rows: [(time: Double, values: [Double])]) -> CSVExportInput {
        CSVExportInput(documentName: "Model", lingo: ModelField.generic.lingo, units: ModelField.generic.units, compartmentNames: names, rows: rows)
    }

    private func text(_ input: CSVExportInput) throws -> String {
        String(decoding: try input.csv.get(), as: UTF8.self)
    }

    @Test func writesAHeaderAndARowForEachTime() throws {
        let csv = try text(export(rows: [(0, [1, 0]), (0.5, [0.25, 4.2e-9])]))
        #expect(csv == "Time (d),Plasma,\"Tissue, soft\"\r\n0,1.000000000e+00,0.000000000e+00\r\n0.5,2.500000000e-01,4.200000000e-09")
    }

    @Test func readsBackAsTheSameTable() throws {
        let csv = try text(export(names: ["The \"slow\" pool", "Two\nlines"], rows: [(1, [2, 3])]))
        #expect(try csvTable.parseAll(csv[...]).get().first == ["Time (d)", "The \"slow\" pool", "Two\nlines"])
    }

    /// A new run with as many rows is a different export: the old one must not stay on the share button.
    @Test func differentResultsAreDifferentExports() {
        #expect(export(rows: [(0, [1, 0])]) == export(rows: [(0, [1, 0])]))
        #expect(export(rows: [(0, [1, 0])]) != export(rows: [(0, [1, 0.5])]))
    }
}

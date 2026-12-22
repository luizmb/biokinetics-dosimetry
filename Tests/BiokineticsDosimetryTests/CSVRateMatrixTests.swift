import Domain
import Foundation
import Parser
import Testing

@Suite struct CSVRateMatrixTests {
    private func parse(_ text: String) -> Result<CompartmentalModel, CSVParseError> {
        parseCSVRateMatrix(data: Data(text.utf8))
    }

    /// Each connection as "from>to=rate", by compartment name.
    private func connections(_ text: String) throws -> [String] {
        let model = try parse(text).get()
        let names = Dictionary(uniqueKeysWithValues: model.compartments.map { ($0.id, $0.name) })
        return model.connections.map { "\(names[$0.from] ?? "?")>\(names[$0.to] ?? "?")=\($0.rate)" }
    }

    @Test func readsRatesFromRowToColumn() throws {
        let csv = "Name,Plasma,Tissue,Urine\nPlasma,,0.5,0.2\nTissue,0.3,,\nUrine,,,\n"
        #expect(try connections(csv) == ["Plasma>Tissue=0.5", "Plasma>Urine=0.2", "Tissue>Plasma=0.3"])
        let model = try parse(csv).get()
        #expect(model.compartments.map(\.id) == ["c0", "c1", "c2"])
        #expect(model.compartments.filter(\.intake).map(\.name) == ["Plasma"])
        #expect(model.compartments.filter(\.dispose).map(\.name) == ["Urine"])
    }

    @Test func sharesTheIntakeBetweenCompartmentsNothingFlowsInto() throws {
        let model = try parse(",A,B,C\nA,,,1\nB,,,2").get()
        #expect(model.compartments.map(\.fraction) == [0.5, 0.5, 0])
    }

    @Test(arguments: ["\n", "\r\n", "\r"])
    func acceptsAnyLineBreakAndBlankLines(lineBreak: String) throws {
        #expect(try connections([",A,B", "", "A,,1", "  ", "B,,", ""].joined(separator: lineBreak)) == ["A>B=1.0"])
    }

    @Test func blankHeaderDoesNotShiftTheColumnsAfterIt() throws {
        #expect(try connections(",A,,B\nA,,9,2\nB,3,9,") == ["A>B=2.0", "B>A=3.0"])
    }

    @Test func trailingBlankColumnsAreIgnored() throws {
        #expect(try connections(",A,B,,\nA,,1,,\nB,,,,") == ["A>B=1.0"])
    }

    @Test func duplicateColumnsFailInsteadOfCrashing() {
        #expect(parse(",Plasma,Tissue,Plasma\nPlasma,,1,2") == .failure(.duplicateCompartment(name: "Plasma")))
    }

    @Test func duplicateRowsFail() {
        #expect(parse(",A,B\nA,,1\nA,,2") == .failure(.duplicateCompartment(name: "A")))
    }

    @Test func quotedCellsHoldCommasQuotesAndLineBreaks() throws {
        let csv = "Name, \"Tissue, soft\" ,\"The \"\"slow\"\" pool\",\"Two\nlines\"\n\"Tissue, soft\",,\"0.5\",1\n"
        #expect(try parse(csv).get().compartments.map(\.name) == ["Tissue, soft", "The \"slow\" pool", "Two\nlines"])
        #expect(try connections(csv).count == 2)
    }

    @Test func quoteInsideAnUnquotedCellIsText() throws {
        #expect(try parse(",5\" pipe,B\nB,1,").get().compartments.map(\.name) == ["5\" pipe", "B"])
    }

    @Test func malformedQuotesFailWithTheLine() {
        #expect(parse(",A,B\nA,,\"1") == .failure(.malformed(line: 2, expected: ["closing quote"])))
        guard case .failure(.malformed(line: 2, _)) = parse(",A,B\nA,,\"1\"2\nB,,") else {
            Issue.record("text after a closing quote should be malformed on line 2")
            return
        }
    }

    @Test func zeroSelfAndNonNumericRatesMakeNoConnection() throws {
        #expect(try connections(",A,B\nA,5,0\nB,x,\nUnknown,1,1").isEmpty)
    }

    @Test func shortRowsAreAccepted() throws {
        #expect(try connections(",A,B,C\nB,1\nC") == ["B>A=1.0"])
    }

    @Test func readsLatin1() throws {
        let data = try #require(",Fígado,B\nB,1,".data(using: .isoLatin1))
        #expect(try parseCSVRateMatrix(data: data).get().compartments.first?.name == "Fígado")
    }

    @Test func rejectsFilesWithoutAMatrix() {
        #expect(parse("") == .failure(.tooFewRows))
        #expect(parse(",A,B") == .failure(.tooFewRows))
        #expect(parse("Name,,\nA,1,2") == .failure(.noCompartments))
    }
}

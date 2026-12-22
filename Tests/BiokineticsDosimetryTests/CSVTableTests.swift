import FP
import Parser
import Testing

@Suite struct CSVTableTests {
    private func written(_ table: [[String]]) -> String? {
        (try? csvTable.print(table).get()).map { String($0) }
    }

    @Test func quotesOnlyTheCellsThatNeedThem() {
        #expect(written([["Time (d)", "Tissue, soft"], ["1", "say \"hi\""], [" padded ", "two\nlines"]])
            == "Time (d),\"Tissue, soft\"\r\n1,\"say \"\"hi\"\"\"\r\n\" padded \",\"two\nlines\"")
    }

    @Test(arguments: [
        [[""]],
        [["", ""], ["", ""]],
        [["a", "b"], ["c"]],
        [["\""], ["\"\""], [","], ["\r\n"], ["\r"], [" \"x\" "]],
        [["Fígado", "肝臓", "\t"], ["1.5e-9", "-0", "=A1"]]
    ])
    func whatIsWrittenReadsBackTheSame(table: [[String]]) {
        #expect(csvTable.printParseViolation(table) == nil)
    }

    @Test(arguments: [[], [[]], [["a"], []]] as [[[String]]])
    func refusesTablesTextCannotHold(table: [[String]]) {
        #expect(written(table) == nil)
    }
}

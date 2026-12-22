import FP

/// CSV text as rows of cells (RFC 4180), read and written: cells separated by commas, rows by line breaks.
///
/// Reading, a cell in double quotes may hold commas, line breaks and doubled quotes (`""` is one `"`), spaces around
/// the quotes are allowed, and a quote inside an unquoted cell is an ordinary character. Any line break ends a row.
///
/// Writing, only the cells that need quotes get them, and rows end in CRLF. A table that can be written reads back
/// the same; one without rows, or with a row without cells, can't be, since text always holds at least one cell.
public let csvTable: CSVCodec<[[String]]> = csvRow.separated(by: csvLineBreak)

public typealias CSVCodec<A: Sendable> = StringCodec<A, ParseError<String.Index>>

private typealias CSVParser<A: Sendable> = StringParser<A, ParseError<String.Index>>

// MARK: - Grammar

private let csvLineBreak = CSVCodec<Void>(
    parser: CSVParser<Character>.satisfy("line break", \.isNewline).map { _ in () },
    printer: .literal("\r\n")
)

private let csvRow = csvCell.separated(by: .literal(","))

private let csvCell = CSVCodec<String>(
    parser: csvQuotedCell <|> csvPlainCell,
    printer: Printer { cell in
        Printer<Substring, ParseError<String.Index>, String, String>
            .write(cell) { $0.append(contentsOf: needsQuotes(cell) ? quoted(cell) : cell) }
    }
)

private extension Biparser where Input == Substring, E == ParseError<String.Index>, U == V {
    /// One or more of these, with `separator` between them.
    func separated(by separator: CSVCodec<Void>) -> CSVCodec<[V]> {
        CSVCodec<[V]>(
            parser: parser.sepBy1(separator.parser),
            printer: printer.sepBy(separator.printer).comap { values in
                values.isEmpty ? .failure(ParseError(expected: ["at least one cell"])) : .success(values)
            }
        )
    }
}

// MARK: - Reading a cell

private let csvSpaces = CSVParser<Substring>.prefix { $0.isWhitespace && !$0.isNewline }

private let csvQuote = CSVParser<Void>.literal("\"")

private let csvQuotedCharacter = CSVParser<Void>.literal("\"\"").map { _ in Character("\"") }
    <|> CSVParser<Character>.satisfy("character") { $0 != "\"" }

/// Only the opening quote backtracks: once a cell is quoted, a missing closing quote is an error.
private let csvQuotedCell = (csvSpaces *> csvQuote).attempt()
    *> csvQuotedCharacter.many().map { String($0) }
    <* csvQuote.expecting("closing quote")
    <* csvSpaces

private let csvPlainCell = CSVParser<Substring>.prefix { $0 != "," && !$0.isNewline }.map { String($0) }

// MARK: - Writing a cell

/// Spaces at the ends don't strictly need them, but some readers trim an unquoted cell.
private func needsQuotes(_ cell: String) -> Bool {
    cell.contains { $0 == "," || $0 == "\"" || $0.isNewline }
        || cell.first?.isWhitespace == true
        || cell.last?.isWhitespace == true
}

private func quoted(_ cell: String) -> String {
    "\"" + cell.map { $0 == "\"" ? "\"\"" : String($0) }.joined() + "\""
}

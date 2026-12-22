import FP

/// CSV text as rows of cells (RFC 4180): cells separated by commas, rows by line breaks.
///
/// A cell in double quotes may hold commas, line breaks and doubled quotes (`""` is one `"`). Spaces around the
/// quotes are allowed. A quote inside an unquoted cell is an ordinary character.
let csvTable: CSVParser<[[String]]> = csvCell.sepBy1(.literal(",")).sepBy1(csvLineBreak)

typealias CSVParser<A: Sendable> = StringParser<A, ParseError<String.Index>>

// MARK: - Grammar

private let csvLineBreak = CSVParser<Character>.satisfy("line break", \.isNewline)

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

private let csvCell = csvQuotedCell <|> csvPlainCell

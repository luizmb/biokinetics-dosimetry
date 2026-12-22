import FP
import Foundation

// MARK: - Symbols

/// How a locale writes numbers, as a plain value. Whoever owns the locale (the world) makes it; nothing here
/// asks the device.
public struct NumberSymbols: Hashable, Sendable {
    public let decimalSeparator: Character

    public init(decimalSeparator: Character) {
        self.decimalSeparator = decimalSeparator
    }

    /// The symbols of the locale it's given.
    public init(locale: Locale) {
        self.init(decimalSeparator: locale.decimalSeparator?.first ?? ".")
    }
}

// MARK: - Codec

/// A number in an editable field: one description that reads it and writes it.
public typealias NumberCodec = StringCodec<Double, ParseError<String.Index>>

/// The codec of a finite number with `symbols`: "-12,5", ",5", "1,2e-5".
///
/// Digits aren't grouped, in either direction. A grouping separator is the decimal separator of some other
/// locale, so accepting it would read "0.001" as 1 where the comma is the decimal separator; it's an error instead.
///
/// Writes plain decimals, since a decimal keyboard has no "e", except below 1e-12 and from 1e15, and at most 15
/// significant digits: any number typed with that many reads back the same, and the noise a unit conversion
/// leaves in the last bits isn't shown.
public func numberCodec(_ symbols: NumberSymbols) -> NumberCodec {
    NumberCodec(
        parser: numberParser(symbols),
        printer: Printer { value in
            value.isFinite
                ? NumberPrinter.write(value) { $0.append(contentsOf: numberText(value, symbols)) }
                : NumberPrinter.failing(ParseError(expected: ["a finite number"]))
        }
    )
}

private typealias NumberPrinter = Printer<Substring, ParseError<String.Index>, Double, Double>

public extension Biparser where Input == Substring, E == ParseError<String.Index>, U == Double, V == Double {
    /// The same text for a value held in the unit `iso` starts from: read, it's converted back.
    func measured(in iso: Iso<Double, Double>) -> NumberCodec {
        map(iso.partial().inverted)
    }

    /// The number `text` is, all of it but the spaces around it.
    func value(of text: String) -> Double? {
        try? parser.parseAll(text.trimmingCharacters(in: .whitespaces)[...]).get()
    }

    /// `value` as editable text; empty if it isn't finite.
    func text(of value: Double) -> String {
        (try? print(value).get()).map { String($0) } ?? ""
    }
}

// MARK: - Reading

private typealias TextParser<A: Sendable> = StringParser<A, ParseError<String.Index>>

/// Any script's decimal digits, as ASCII.
private let digits = TextParser<Character>
    .satisfy("digit") { $0.unicodeScalars.count == 1 && $0.unicodeScalars.first?.properties.numericType == .decimal }
    .some()
    .map { $0.compactMap(\.wholeNumberValue).map { String($0) }.joined() }

private let minus = TextParser<Character>.satisfy("minus sign") { $0 == "-" || $0 == "\u{2212}" }.map { _ in "-" }

private let exponentSign = minus <|> TextParser<Character>.satisfy("plus sign") { $0 == "+" }.map { _ in "" }

private let exponent = TextParser<Character>.satisfy("exponent") { $0 == "e" || $0 == "E" }
    *> exponentSign.optional().zip(digits).map { "e" + ($0 ?? "") + $1 }

private func numberParser(_ symbols: NumberSymbols) -> TextParser<Double> {
    let separator = TextParser<Character>.satisfy("decimal separator") { $0 == symbols.decimalSeparator }
    // "12", "12," and "12,5"; then ",5".
    let fraction = (separator *> digits.optional()).map { $0.map { "." + $0 } ?? "" }
    let whole = digits.zip(fraction.optional()).map { $0 + ($1 ?? "") }
    let fractionOnly = (separator *> digits).map { "0." + $0 }

    return minus.optional().zip(whole <|> fractionOnly).zip(exponent.optional())
        .map { ($0.0 ?? "") + $0.1 + ($1 ?? "") }
        .flatMap { text in
            Double(text).filter(\.isFinite).map(TextParser<Double>.pure) ?? .fail(expected: "a finite number")
        }
}

// MARK: - Writing

private func numberText(_ value: Double, _ symbols: NumberSymbols) -> String {
    // C's format, never a locale's: the separator is put in below.
    let rounded = Double(String(format: "%.15g", value)) ?? value
    let plain = rounded == 0 || (1e-12 ..< 1e15).contains(abs(rounded))
    let written = plain ? plainText(rounded) : "\(rounded)".replacingOccurrences(of: ".0e", with: "e")
    return written.map { $0 == "." ? String(symbols.decimalSeparator) : String($0) }.joined()
}

/// `value` without an exponent or trailing zeros: 4.2e-9 is "0.0000000042".
private func plainText(_ value: Double) -> String {
    Decimal(string: "\(value == 0 ? 0 : value)").map { "\($0)" } ?? "\(value)"
}

private extension Optional {
    func filter(_ isIncluded: (Wrapped) -> Bool) -> Self {
        flatMap { isIncluded($0) ? $0 : nil }
    }
}

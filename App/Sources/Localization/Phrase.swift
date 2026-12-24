import Foundation

/// A text by its catalog key and arguments, until someone holding the reader's language turns it into words
/// (see ``Texts``).
///
/// It stands in for Foundation's `LocalizedStringResource` where there is none, so ``L``, the view states and the
/// effects are written once.
public struct Phrase: Sendable, Hashable, ExpressibleByStringInterpolation {
    public enum Argument: Sendable, Hashable {
        case text(String)
        case integer(Int)
    }

    /// The text as the catalog's key spells it: `%@` where a text goes, `%lld` where a whole number does.
    public let key: String
    public let arguments: [Argument]

    public init(key: String, arguments: [Argument] = []) {
        self.key = key
        self.arguments = arguments
    }

    public init(stringLiteral value: String) {
        self.init(key: value)
    }

    public init(stringInterpolation: StringInterpolation) {
        self.init(key: stringInterpolation.key, arguments: stringInterpolation.arguments)
    }

    public struct StringInterpolation: StringInterpolationProtocol {
        fileprivate var key = ""
        fileprivate var arguments: [Argument] = []

        public init(literalCapacity: Int, interpolationCount: Int) {}

        public mutating func appendLiteral(_ literal: String) {
            key += literal
        }

        public mutating func appendInterpolation(_ text: String) {
            key += "%@"
            arguments.append(.text(text))
        }

        public mutating func appendInterpolation(_ number: Int) {
            key += "%lld"
            arguments.append(.integer(number))
        }
    }
}

extension Phrase {
    /// The number a plural agrees with: the first whole one.
    var count: Int? {
        arguments.lazy.compactMap { if case let .integer(number) = $0 { number } else { nil } }.first
    }
}

extension Phrase.Argument {
    func written(in locale: Locale) -> String {
        switch self {
        case let .text(text): text
        case let .integer(number): number.formatted(.number.locale(locale))
        }
    }
}

#if !canImport(SwiftUI)
public typealias LocalizedStringResource = Phrase
public typealias LocalizedStringKey = Phrase
#endif

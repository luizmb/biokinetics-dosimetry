import Foundation

/// The string catalog, as one small file made from `Localizable.xcstrings`: every text in every language.
/// For where Foundation can't read the catalog itself.
public struct Texts: Sendable, Equatable, Decodable {
    public enum Entry: Sendable, Equatable, Decodable {
        case text(String)
        /// By plural category: "one", "few", "other"… and "zero" where the catalog words nothing apart.
        case plural([String: String])

        public init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            self = if let text = try? container.decode(String.self) { .text(text) } else { .plural(try container.decode([String: String].self)) }
        }
    }

    /// The language the keys are written in.
    public let source: String
    /// By key, then by language.
    public let texts: [String: [String: Entry]]

    public init(source: String, texts: [String: [String: Entry]]) {
        self.source = source
        self.texts = texts
    }
}

// MARK: - Whose language

public extension Texts {
    /// The catalog's language for a reader: theirs, else the same language and script from another region, else the
    /// source's.
    func language(for locale: Locale) -> String {
        let wanted = locale.language
        let sameLanguage = Set(texts.values.flatMap(\.keys)).sorted().filter {
            let language = Locale.Language(identifier: $0)
            return language.languageCode == wanted.languageCode && script(of: language) == script(of: wanted)
        }
        return sameLanguage.first { Locale.Language(identifier: $0).region == wanted.region } ?? sameLanguage.first ?? source
    }

    /// The texts in `locale`'s language, the numbers in them written as `locale` does.
    func phrase(in locale: Locale) -> @Sendable (Phrase) -> String {
        let language = language(for: locale)
        let entries = texts.compactMapValues { $0[language] ?? $0[source] }
        let category = pluralCategory(Locale.Language(identifier: language).languageCode?.identifier ?? "en", region: locale.language.region?.identifier)
        return { phrase in
            fill(
                entries[phrase.key].map { template($0, count: phrase.count ?? 0, category: category) ?? phrase.key } ?? phrase.key,
                with: phrase.arguments.map { $0.written(in: locale) }
            )
        }
    }
}

private func script(of language: Locale.Language) -> String? {
    Locale.Language(identifier: language.maximalIdentifier).script?.identifier
}

private func template(_ entry: Texts.Entry, count: Int, category: (Int) -> String) -> String? {
    switch entry {
    case let .text(text): text
    case let .plural(forms): (count == 0 ? forms["zero"] : nil) ?? forms[category(count)] ?? forms["other"]
    }
}

// MARK: - Plurals

/// CLDR's cardinal rule for whole numbers in the catalog's languages. The region matters to Portuguese: Portugal counts
/// zero in the plural, Brazil's rule doesn't.
private func pluralCategory(_ language: String, region: String?) -> @Sendable (Int) -> String {
    switch (language, region) {
    case ("zh", _): { _ in "other" }
    case ("pl", _): polishCategory
    case ("pt", "PT"): { abs($0) == 1 ? "one" : "other" }
    case ("pt", _), ("fr", _): { abs($0) < 2 ? "one" : "other" }
    default: { abs($0) == 1 ? "one" : "other" }
    }
}

@Sendable private func polishCategory(_ number: Int) -> String {
    switch (abs(number), abs(number) % 10, abs(number) % 100) {
    case (1, _, _): "one"
    case (_, _, 12 ... 14): "many"
    case (_, 2 ... 4, _): "few"
    default: "many"
    }
}

// MARK: - Arguments

/// `template` with its placeholders filled: `%@` and `%lld` in turn, `%2$@` by position, `%%` a percent sign.
private func fill(_ template: String, with arguments: [String]) -> String {
    var written = ""
    var next = 0
    var rest = template[...]
    while let percent = rest.firstIndex(of: "%") {
        written += rest[..<percent]
        rest = rest[percent...].dropFirst()
        if rest.first == "%" {
            written += "%"
            rest = rest.dropFirst()
            continue
        }
        let digits = rest.prefix(while: \.isNumber)
        let position = rest.dropFirst(digits.count).first == "$" ? Int(digits) : nil
        let kind = position == nil ? rest : rest.dropFirst(digits.count + 1)
        guard let length = kind.hasPrefix("@") ? 1 : kind.hasPrefix("lld") ? 3 : nil else {
            written += "%"
            continue
        }
        let index = position.map { $0 - 1 } ?? next
        written += arguments.indices.contains(index) ? arguments[index] : ""
        next = index + 1
        rest = kind.dropFirst(length)
    }
    return written + rest
}

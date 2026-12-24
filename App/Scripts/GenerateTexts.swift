#!/usr/bin/env swift
// Writes the string catalog as the one small file `Texts` reads, for platforms whose Foundation can't read the
// catalog itself:
//
//     swift Scripts/GenerateTexts.swift <Localizable.xcstrings> <texts.json>
//
// By key, then by language: the text, or its plural forms by category.
import Foundation

struct Catalog: Decodable {
    struct Entry: Decodable {
        let localizations: [String: Localization]?
    }

    struct Localization: Decodable {
        let stringUnit: Unit?
        let variations: Variations?
    }

    struct Variations: Decodable {
        let plural: [String: Form]?
    }

    struct Form: Decodable {
        let stringUnit: Unit
    }

    struct Unit: Decodable {
        let value: String
    }

    let sourceLanguage: String
    let strings: [String: Entry]
}

let arguments = CommandLine.arguments.dropFirst()
guard arguments.count == 2, let catalogPath = arguments.first, let outputPath = arguments.last else {
    FileHandle.standardError.write(Data("usage: GenerateTexts.swift <Localizable.xcstrings> <texts.json>\n".utf8))
    exit(1)
}

let catalog = try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: URL(fileURLWithPath: catalogPath)))
let texts: [String: [String: Any]] = catalog.strings.mapValues { entry in
    (entry.localizations ?? [:]).compactMapValues { localization in
        localization.stringUnit?.value ?? localization.variations?.plural?.mapValues(\.stringUnit.value)
    }
}
let output = try JSONSerialization.data(
    withJSONObject: ["source": catalog.sourceLanguage, "texts": texts],
    options: [.sortedKeys, .withoutEscapingSlashes]
)
try output.write(to: URL(fileURLWithPath: outputPath), options: .atomic)
print("\(texts.count) strings")

import Foundation
import Localization
import Testing

@Suite struct TextsTests {
    private let texts = Texts(source: "en-GB", texts: [
        "Home": ["pt-BR": .text("Início"), "pl": .text("Start")],
        "Copy of %@": ["pt-BR": .text("Cópia de %@")],
        "%@ to %@": ["pt-BR": .text("para %2$@, de %1$@")],
        "%lld%% of %@": ["pt-BR": .text("%lld%% de %@")],
        "%lld compartments": [
            "en-GB": .plural(["one": "%lld compartment", "other": "%lld compartments"]),
            "pt-BR": .plural(["zero": "%lld compartimentos", "one": "%lld compartimento", "other": "%lld compartimentos"]),
            "pl": .plural(["one": "%lld przedział", "few": "%lld przedziały", "many": "%lld przedziałów", "other": "%lld przedziału"]),
            "fr": .plural(["one": "%lld compartiment", "other": "%lld compartiments"]),
            "zh-Hans": .plural(["other": "%lld个隔室"])
        ]
    ])

    private func text(_ phrase: Phrase, _ locale: String) -> String {
        texts.phrase(in: Locale(identifier: locale))(phrase)
    }

    @Test(arguments: [
        ("pt_BR", "pt-BR"), ("pt_PT", "pt-BR"), ("pl_PL", "pl"), ("fr_CA", "fr"), ("en_US", "en-GB"),
        ("zh_CN", "zh-Hans"), ("zh_TW", "en-GB"), ("ja_JP", "en-GB")
    ])
    func findsTheReadersLanguage(locale: String, language: String) {
        #expect(texts.language(for: Locale(identifier: locale)) == language)
    }

    @Test func fillsTheArgumentsInTheirPlaces() {
        #expect(text("Copy of \("Iodo")", "pt_BR") == "Cópia de Iodo")
        #expect(text("\("A") to \("B")", "pt_BR") == "para B, de A")
        #expect(text("\(50)% of \("A")", "pt_BR") == "50% of A")
        #expect(text(Phrase(key: "%lld%% of %@", arguments: [.integer(50), .text("A")]), "pt_BR") == "50% de A")
    }

    @Test func aTextTheCatalogLacksIsItsKey() {
        #expect(text("Not there: \("100%")", "pt_BR") == "Not there: 100%")
        #expect(text("Home", "de_DE") == "Home")
    }

    @Test(arguments: [
        ("en_GB", 0, "0 compartments"), ("en_GB", 1, "1 compartment"), ("en_GB", 1234, "1,234 compartments"),
        ("pt_BR", 0, "0 compartimentos"), ("pt_BR", 1, "1 compartimento"), ("pt_BR", 2, "2 compartimentos"),
        ("pl_PL", 1, "1 przedział"), ("pl_PL", 3, "3 przedziały"), ("pl_PL", 5, "5 przedziałów"),
        ("pl_PL", 12, "12 przedziałów"), ("pl_PL", 22, "22 przedziały"),
        ("fr_FR", 0, "0 compartiment"), ("fr_FR", 2, "2 compartiments"), ("zh_CN", 1, "1个隔室")
    ])
    func agreesWithTheNumber(locale: String, count: Int, expected: String) {
        #expect(text("\(count) compartments", locale) == expected)
    }

    @Test func readsTheCatalogsFile() throws {
        let file = #"{"source":"en-GB","texts":{"Home":{"pt-BR":"Início"},"%lld days":{"pt-BR":{"one":"%lld dia","other":"%lld dias"}}}}"#
        #expect(try JSONDecoder().decode(Texts.self, from: Data(file.utf8)) == Texts(source: "en-GB", texts: [
            "Home": ["pt-BR": .text("Início")],
            "%lld days": ["pt-BR": .plural(["one": "%lld dia", "other": "%lld dias"])]
        ]))
    }
}

import AppDomain
import Foundation
import HomeFeature
import Localization
import SwiftRex
import SwiftRexTesting
import Testing

@Suite("Texts in the injected language")
struct LocalizerTests {
    @Test("a localizer writes in the locale it was given, not the device's", arguments: [("en-GB", "12,345"), ("pt-BR", "12.345"), ("de-DE", "12.345")])
    func usesItsLocale(locale: String, expected: String) {
        #expect(L.localizer(Locale(identifier: locale))("\(12345)") == expected)
    }

    @Test("a field's words go through the localizer")
    func fieldWords() {
        let words = FieldWords(.pharmacology) { "<" + $0.key + ">" }
        #expect(words.time == "<h>")
        #expect(words.substance == "<Substance>")
        #expect(words.substances == "<Substances>")
    }
}

import AppDomain
import FP
import Foundation
import Testing

@Suite struct NumberCodecTests {
    private func codec(_ identifier: String) -> NumberCodec {
        numberCodec(NumberSymbols(locale: Locale(identifier: identifier)))
    }

    @Test(arguments: ["de_DE", "pt_BR", "es_ES", "fr_FR", "pl_PL", "it_IT"])
    func commaLocalesReadTheCommaAndRefuseThePoint(identifier: String) {
        #expect(codec(identifier).value(of: "0,001") == 0.001)
        #expect(codec(identifier).value(of: "0.001") == nil)
        #expect(codec(identifier).value(of: "1.234") == nil)
        #expect(codec(identifier).text(of: 1234.5) == "1234,5")
    }

    @Test(arguments: ["en_GB", "zh_Hans_CN"])
    func pointLocalesReadThePointAndRefuseTheComma(identifier: String) {
        #expect(codec(identifier).value(of: "0.001") == 0.001)
        #expect(codec(identifier).value(of: "0,001") == nil)
        #expect(codec(identifier).value(of: "1,234") == nil)
        #expect(codec(identifier).text(of: 1234.5) == "1234.5")
    }

    @Test(arguments: [("12", 12), (" 12,5 ", 12.5), ("5,", 5), (",5", 0.5), ("-3,2", -3.2), ("1,2e-5", 1.2e-5), ("1E+3", 1000), ("٣", 3)] as [(String, Double)])
    func reads(text: String, value: Double) {
        #expect(codec("de_DE").value(of: text) == value)
    }

    @Test(arguments: ["", "-", ",", "1e", "1e-", "1,2,3", "1 234", "12 d", "nan", "inf", "1e999", "五"])
    func refuses(text: String) {
        #expect(codec("de_DE").value(of: text) == nil)
    }

    @Test(arguments: [(0, "0"), (-0.0, "0"), (2, "2"), (0.5, "0,5"), (4.2e-9, "0,0000000042"), (1e-13, "1e-13"), (1.5e-13, "1,5e-13"), (1.6425e12, "1642500000000"), (0.1 + 0.2, "0,3"), (.infinity, ""), (.nan, "")] as [(Double, String)])
    func writes(value: Double, text: String) {
        #expect(codec("de_DE").text(of: value) == text)
    }

    @Test(arguments: ["de_DE", "en_GB"], [0, 1, 0.1, -8.32, 1.0 / 3, 6.02214076e23, 1.602e-19, 1_642_500_000_000, 9.99999999999999e14, 1e15])
    func whatItWritesReadsBackToFifteenDigits(identifier: String, value: Double) throws {
        let read = try #require(codec(identifier).value(of: codec(identifier).text(of: value)))
        #expect(abs(read - value) <= abs(value) * 1e-14)
        #expect(codec(identifier).text(of: read) == codec(identifier).text(of: value))
    }

    @Test(arguments: ["de_DE", "en_GB"])
    func anyNumberOfFifteenDigitsReadsBackExactly(identifier: String) {
        let number = Gen<SplitMix64, Int>.int(in: -999_999_999_999_999 ... 999_999_999_999_999).flatMap { digits in
            Gen<SplitMix64, Int>.int(in: -30 ... 15).map { Double("\(digits)e\($0)") ?? .nan }
        }
        #expect(codec(identifier).printParseViolation(forAll: number, count: 1_000, using: SplitMix64(seed: 1)) == nil)
    }

    @Test func aMeasuredCodecReadsAndWritesTheUnitAndHoldsTheCanonicalValue() {
        let units = ModelField.pharmacology.units
        let time = codec("de_DE").measured(in: units.time.iso)
        #expect(time.value(of: "12") == 0.5)
        #expect(time.text(of: 0.5) == "12")
        let rate = codec("de_DE").measured(in: units.rate.iso)
        #expect(rate.value(of: "0,5").map { abs($0 - 12) < 1e-12 } == true)
        #expect(rate.text(of: 12) == "0,5")
        #expect(rate.text(of: 0) == "0")
    }
}

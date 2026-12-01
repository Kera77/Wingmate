import Foundation
import Testing
@testable import Wingmate

/// Currency conversion at the day's rate in the calculator (spec SZ-36…SZ-44).
@MainActor
struct CurrencyTests {
    private let now = Date()

    private var rates: CurrencyRates {
        CurrencyRates(day: CurrencyRateService.lastPublication(before: now), source: "MNB",
                      forints: ["HUF": 1, "EUR": 400, "USD": 350, "GBP": 450, "JPY": 2.5], fetched: now)
    }

    @Test func theMNBAnswerIsRead() throws {
        let answer = "<s:Envelope><GetCurrentExchangeRatesResult>&lt;MNBCurrentExchangeRates&gt;&lt;Day date=\"2026-12-01\"&gt;"
            + "&lt;Rate unit=\"1\" curr=\"EUR\"&gt;368,44000&lt;/Rate&gt;&lt;Rate unit=\"100\" curr=\"JPY\"&gt;211,22000&lt;/Rate&gt;"
            + "&lt;/Day&gt;&lt;/MNBCurrentExchangeRates&gt;</GetCurrentExchangeRatesResult></s:Envelope>"
        let parsed = try #require(CurrencyRateService.parseMNB(answer))
        #expect(parsed.source == "MNB")
        #expect(parsed.forints["EUR"] == 368.44)
        #expect(abs((parsed.forints["JPY"] ?? 0) - 2.1122) < 0.0001)
        #expect(parsed.forints["HUF"] == 1)
    }

    @Test func theECBAnswerIsReadInForints() throws {
        let xml = "<Cube time='2026-12-01'><Cube currency='USD' rate='1.04'/><Cube currency='HUF' rate='390.00'/></Cube>"
        let parsed = try #require(CurrencyRateService.parseECB(xml))
        #expect(parsed.forints["EUR"] == 390)
        #expect(abs((parsed.forints["USD"] ?? 0) - 375) < 0.001)
    }

    @Test func aLineConvertsToItsTargetOrForints() throws {
        let toEuro = try #require(CurrencyMath.evaluate("010 huf to eur", rates: rates, now: now))
        #expect(toEuro.value == 0.025)
        #expect(toEuro.code == "EUR")
        #expect(CurrencyMath.evaluate("€10 in huf", rates: rates, now: now)?.value == 4000)
        #expect(CurrencyMath.evaluate("10 eur + 5 usd -> huf", rates: rates, now: now)?.value == 5750)
        #expect(CurrencyMath.evaluate("(100+20) usd → gbp", rates: rates, now: now).map { CurrencyMath.round($0.value ?? 0) } == 93.33)
        // Without a target: forints, and euros for forints.
        #expect(CurrencyMath.evaluate("10 eur", rates: rates, now: now)?.code == "HUF")
        #expect(CurrencyMath.evaluate("1000 Ft", rates: rates, now: now)?.code == "EUR")
        #expect(CurrencyMath.evaluate("5 km in mi", rates: rates, now: now) == nil)
        #expect(CurrencyMath.evaluate("10 eur", rates: nil, now: now)?.value == nil)
    }

    @Test func theSheetKeepsCurrencyInVariablesAndSums() {
        CurrencyMath.use(rates)
        defer { CurrencyMath.use(nil) }
        let sheet = CalculatorSheet.analyze(["ár = 120 eur", "ár to huf", "", "10 eur to eur", "5 usd to eur", ""])
        #expect(sheet.lines[0].result == "120 EUR")
        #expect(sheet.lines[1].value == 48_000)
        #expect(sheet.lines[1].note?.hasPrefix("1 EUR = 400 HUF · MNB") == true)
        // The block's Σ in the first line's currency.
        #expect(sheet.blocks.last?.unit == "EUR")
        #expect(abs((sheet.blocks.last?.value ?? 0) - 14.38) < 0.01)
        #expect(CalculatorResultsView.clipboardText(for: "3\u{00A0}864 HUF") == "3864")
    }

    @Test func ratesAreDueAfterTheNextPublication() {
        let old = CurrencyRates(day: Date(timeIntervalSinceNow: -10 * 86_400), source: "MNB", forints: ["HUF": 1], fetched: .distantPast)
        #expect(old.isDue())
        #expect(old.isStale())
        #expect(!rates.isDue(now: now))
        let holiday = CurrencyRates(day: old.day, source: "MNB", forints: ["HUF": 1], fetched: Date())
        #expect(!holiday.isStale())
    }
}

import Foundation
import Testing
@testable import Wingmate

/// Text, QR, colour and the watched areas (spec SH-44…SH-46, WA-2).
struct ScreenToolsTests {
    @Test func colourFormats() {
        #expect(ColorFormat.hex.text(red: 30 / 255, green: 144 / 255, blue: 1) == "#1E90FF")
        #expect(ColorFormat.rgb.text(red: 30 / 255, green: 144 / 255, blue: 1) == "rgb(30, 144, 255)")
        #expect(ColorFormat.hsl.text(red: 1, green: 0, blue: 0) == "hsl(0, 100%, 50%)")
    }

    @Test func onlyWebLinksOpen() {
        #expect(ScreenTools.webLink("https://example.com") != nil)
        #expect(ScreenTools.webLink("WIFI:S:home;;") == nil)
    }

    @Test func numbersAndRules() {
        #expect(ScreenWatch.firstNumber(in: "Progress 73%") == 73)
        #expect(ScreenWatch.firstNumber(in: "1 234,5 Ft") == 1234.5)
        let now = Date()
        #expect(ScreenWatch.isMet(.reaches(100, atLeast: true), reading: "100%", changed: true, changedAt: now, now: now))
        #expect(!ScreenWatch.isMet(.reaches(5, atLeast: false), reading: "7 left", changed: true, changedAt: now, now: now))
        #expect(ScreenWatch.isMet(.shows("done"), reading: "Build Done", changed: false, changedAt: nil, now: now))
        #expect(!ScreenWatch.isMet(.stopsChanging, reading: "a", changed: false, changedAt: nil, now: now))
        #expect(ScreenWatch.isMet(.stopsChanging, reading: "a", changed: false, changedAt: now.addingTimeInterval(-31), now: now))
        #expect(!ScreenWatch.isMet(.changes, reading: "a", changed: false, changedAt: nil, now: now))
    }
}

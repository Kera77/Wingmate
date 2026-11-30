import Foundation
import Testing
@testable import Wingmate

/// Variables, "% of", units and totals (spec SZ-12…SZ-15).
struct CalculatorSheetTests {
    @Test func variablesAndTotals() {
        let results = CalculatorSheet.results(for: ["price = 1200", "price * 2", "total", "", "5 + 5"])
        #expect(results == ["1\u{00A0}200", "2\u{00A0}400", "3\u{00A0}600", nil, "10"])
    }

    @Test func percentOf() {
        #expect(CalculatorSheet.results(for: ["20% of 340"]) == ["68"])
    }

    @Test func units() {
        #expect(UnitConversion.convert("5 km in m") == "5\u{00A0}000 m")
        #expect(UnitConversion.convert("100 c to f") == "212 f")
        #expect(UnitConversion.convert("5 km in kg") == nil)
        #expect(UnitConversion.convert("hello") == nil)
    }

    @Test func plainLinesStayAsBefore() {
        #expect(CalculatorSheet.results(for: ["hello", "Asd: 10*10", "42"]) == [nil, "100", nil])
    }
}

/// Automatic block sums, chains, ans, units, named blocks and comments (spec SZ-19…SZ-31).
struct CalculatorBlockTests {
    @Test func blockSumOnTheEmptyLine() {
        let sheet = CalculatorSheet.analyze(["10*2", "5+5", "", "1+1"])
        #expect(sheet.blocks.count == 1)
        #expect(sheet.blocks[0].footerLine == 2)
        #expect(sheet.blocks[0].shown == "Σ 30")
        #expect(sheet.blocks[0].summaryLine == "Σ = 30")
    }

    @Test func noSumForOneResultOrTotalOrOff() {
        #expect(CalculatorSheet.analyze(["hello", "2*3", ""]).blocks.isEmpty)
        #expect(CalculatorSheet.analyze(["2*3", "4*5", "total", ""]).blocks.isEmpty)
        #expect(CalculatorSheet.analyze(["2*3", "4*5", ""], autoSum: false).blocks.isEmpty)
        #expect(CalculatorSheet.analyze(["2*3", "4*5"]).blocks.isEmpty)
    }

    @Test func variablesDoNotCount() {
        let sheet = CalculatorSheet.analyze(["a = 100", "a * 2", "a + 1", ""])
        #expect(sheet.blocks.first?.value == 301)
    }

    @Test func chainShowsTheEndResult() {
        let sheet = CalculatorSheet.analyze(["100+50", "+20", "*2", "+10%", ""])
        #expect(sheet.lines.map(\.result) == ["150", "170", "340", "374", nil])
        #expect(sheet.blocks.first?.shown == "= 374")
    }

    @Test func ansAndComments() {
        let sheet = CalculatorSheet.analyze(["6*7", "// 1000*1000", "ans + 1", ""])
        #expect(sheet.lines[1].result == nil)
        #expect(sheet.lines[2].result == "43")
        #expect(sheet.blocks.first?.value == 85)
    }

    @Test func unitsAddUpInTheFirstUnit() {
        let sheet = CalculatorSheet.analyze(["2*2,5 km", "100*3 m", ""])
        #expect(sheet.blocks.first?.shown == "Σ 5,3 km")
        #expect(CalculatorSheet.analyze(["2*2,5 km", "1+1", ""]).blocks.isEmpty)
    }

    @Test func namedBlockBecomesAVariable() {
        let sheet = CalculatorSheet.analyze(["Shopping:", "2*500", "3*100", "", "shopping * 2"])
        #expect(sheet.lines[4].result == "2\u{00A0}600")
    }

    @Test func grandTotalAndSelection() {
        let sheet = CalculatorSheet.analyze(["1+1", "2+2", "", "3+3", "4+4", ""])
        #expect(sheet.grandTotal == "Σ all 20")
        #expect(sheet.selectionSummary(0...1) == "Σ 6 · ⌀ 3 · 2 items")
        #expect(CalculatorStore.lines(of: NSRange(location: 0, length: 8), in: "1+1\n2+2\n\n") == 0...1)
    }
}

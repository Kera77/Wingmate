import Foundation
import Observation

/// The calculator notepad's text, shared by the notch and the menu bar panel and kept
/// across restarts (spec SZ-5).
@MainActor
@Observable
final class CalculatorStore {
    private static let key = "calculatorText"
    private let defaults: UserDefaults

    var text: String {
        didSet { defaults.set(text, forKey: Self.key) }
    }

    /// The editor's selection, for the selection sum and the Wings preview (spec SZ-27, SZ-32).
    var selection = NSRange(location: 0, length: 0)

    /// The lines, the trailing empty line included, evaluated together.
    var sheet: CalculatorSheet.Sheet {
        CalculatorSheet.analyze(text.components(separatedBy: "\n"), autoSum: CalculatorSheet.autoSumsBlocks)
    }

    /// The selection sum, or else the grand total, for the status bar (spec SZ-27, SZ-30).
    var status: String? {
        let sheet = sheet
        if selection.length > 0, let lines = Self.lines(of: selection, in: text), let summary = sheet.selectionSummary(lines) {
            return summary
        }
        return sheet.grandTotal
    }

    /// The Σ of the block the caret is in, else nil (spec SZ-32).
    var caretBlockSum: String? {
        guard let line = Self.lines(of: NSRange(location: selection.location, length: 0), in: text)?.lowerBound else { return nil }
        return sheet.block(containing: line)?.shown
    }

    /// The line indexes a range of the text touches.
    nonisolated static func lines(of range: NSRange, in text: String) -> ClosedRange<Int>? {
        let string = text as NSString
        guard range.location <= string.length else { return nil }
        let end = min(NSMaxRange(range), string.length)
        let first = string.substring(to: range.location).components(separatedBy: "\n").count - 1
        var last = string.substring(to: end).components(separatedBy: "\n").count - 1
        // A selection ending right after a newline does not reach into the next line.
        if range.length > 0, end > 0, string.character(at: end - 1) == 10 { last -= 1 }
        return first...max(first, last)
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        text = defaults.string(forKey: Self.key) ?? ""
    }
}

import Foundation

/// Where a result comes from, in the order shown (spec SF-3).
enum SearchSource: CaseIterable, Sendable {
    case apps, settings, files, clipboard, notes, reminders, calendar, shortcuts, chats

    var title: String {
        switch self {
        case .apps: "Apps"
        case .settings: "Settings"
        case .files: "Files"
        case .clipboard: "Clipboard"
        case .notes: "Notes"
        case .reminders: "Reminders"
        case .calendar: "Calendar"
        case .shortcuts: "Shortcuts"
        case .chats: "AI chats"
        }
    }
}

/// What Enter does with a result (spec SF-6).
enum SearchAction: Equatable {
    case app(path: String)
    case settings(SettingsTab)
    case module(FeatureID)
    case file(URL)
    case paste(ClipItem)
    case note(String)
    case reminders
    case day(Date)
    case shortcut(AppleShortcut)
    case chat(UUID)
}

struct SearchResult: Identifiable, Equatable {
    let source: SearchSource
    let key: String
    let title: String
    var detail = ""
    var symbol = "doc"
    let action: SearchAction

    var id: String { "\(source)-\(key)" }
}

struct SearchSection: Identifiable, Equatable {
    let source: SearchSource
    let results: [SearchResult]
    var id: SearchSource { source }
}

/// How well a text fits what was typed (spec SF-4).
struct SearchQuery: Equatable, Sendable {
    static let limit = 6

    let words: [String]
    private let whole: String

    init(_ text: String) {
        whole = Self.folded(text).trimmingCharacters(in: .whitespacesAndNewlines)
        words = whole.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    var isEmpty: Bool { words.isEmpty }

    static func folded(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    /// 0 starts with it, 1 a word starts with it, 2 has every word, 3 only `extra` has them all; nil: no match.
    func rank(_ text: String, extra: String = "") -> Int? {
        guard !isEmpty else { return nil }
        let text = Self.folded(text)
        if text.hasPrefix(whole) { return 0 }
        if words.allSatisfy(text.contains) {
            let starts = text.split { !$0.isLetter && !$0.isNumber }
            return starts.contains { $0.hasPrefix(words[0]) } ? 1 : 2
        }
        guard !extra.isEmpty else { return nil }
        let all = text + " " + Self.folded(extra)
        return words.allSatisfy(all.contains) ? 3 : nil
    }

    /// The best few, equally good ones in the order given.
    func best<Item>(_ items: [Item], text: (Item) -> String, extra: (Item) -> String = { _ in "" }) -> [Item] {
        items.enumerated()
            .compactMap { index, item in rank(text(item), extra: extra(item)).map { (rank: $0, index: index, item: item) } }
            .sorted { ($0.rank, $0.index) < ($1.rank, $1.index) }
            .prefix(Self.limit)
            .map(\.item)
    }
}

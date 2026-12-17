import AppKit
import SwiftUI

extension SearchFeatureView {
    /// Every source's best results; an empty source is left out, as is a module that is off (spec SF-3).
    var sections: [SearchSection] {
        let query = SearchQuery(text)
        guard !query.isEmpty else { return [] }
        return SearchSource.allCases.compactMap { source in
            let results = results(of: source, query)
            return results.isEmpty ? nil : SearchSection(source: source, results: results)
        }
    }

    private func results(of source: SearchSource, _ query: SearchQuery) -> [SearchResult] {
        switch source {
        case .apps:
            query.best(apps, text: \.name).map {
                SearchResult(source: source, key: $0.bundleID, title: $0.name, action: .app(path: $0.path))
            }
        case .settings:
            settingsResults(query)
        case .files:
            files.map {
                SearchResult(
                    source: source, key: $0.path, title: $0.lastPathComponent,
                    detail: ($0.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath, action: .file($0)
                )
            }
        case .clipboard:
            !actions.isEnabled(.clipboard) ? [] : clipResults(query)
        case .notes:
            !actions.isEnabled(.notes) ? [] : query.best(services.notes.notes, text: \.title).map {
                SearchResult(
                    source: source, key: $0.id, title: $0.title, detail: Self.day($0.modifiedDate), symbol: "note.text",
                    action: .note($0.id)
                )
            }
        case .reminders:
            !actions.isEnabled(.reminders) ? [] : query.best(services.reminders.open, text: \.title).map {
                SearchResult(
                    source: source, key: $0.id, title: $0.title, detail: $0.due.map(Self.day) ?? "", symbol: "circle", action: .reminders
                )
            }
        case .calendar:
            !actions.isEnabled(.calendar) ? [] : query.best(upcomingFirst, text: \.title).map {
                SearchResult(
                    source: source, key: "\($0.id)-\($0.start.timeIntervalSince1970)", title: $0.title, detail: Self.day($0.start),
                    symbol: "calendar", action: .day($0.start)
                )
            }
        case .shortcuts:
            !actions.isEnabled(.appleShortcuts) ? [] : query.best(AppleShortcutsStore.shared.shortcuts, text: \.name).map {
                SearchResult(source: source, key: $0.id, title: $0.name, symbol: "square.stack.3d.up.fill", action: .shortcut($0))
            }
        case .chats:
            !actions.isEnabled(.claudeChat) ? [] : query.best(services.chat.chats, text: \.title).map {
                SearchResult(source: source, key: $0.id.uuidString, title: $0.title, symbol: "sparkles", action: .chat($0.id))
            }
        }
    }

    private func settingsResults(_ query: SearchQuery) -> [SearchResult] {
        let modules = FeatureID.allCases.filter { $0 != .search && actions.isEnabled($0) }.map {
            (SearchResult(source: .settings, key: "module-" + $0.rawValue, title: $0.title, detail: "Module", symbol: $0.symbolName,
                          action: .module($0)), "")
        }
        let tabs = SettingsTab.allCases.map {
            (SearchResult(source: .settings, key: $0.rawValue, title: $0.title, detail: "Settings", symbol: $0.symbolName,
                          action: .settings($0)), $0.keywords)
        }
        return query.best(modules + tabs, text: \.0.title, extra: \.1).map(\.0)
    }

    /// The history, then the saved items not in it; a saved item's name counts too.
    private func clipResults(_ query: SearchQuery) -> [SearchResult] {
        let history = services.clipboard.history
        let saved = services.clipboard.saved.filter { item in !history.contains { $0.id == item.id || $0.text == item.text } }
        let texts = (history + saved).filter { $0.kind == .text }
        return query.best(texts, text: \.text, extra: { $0.name ?? "" }).map {
            SearchResult(
                source: .clipboard, key: $0.id.uuidString, title: $0.name ?? $0.text.trimmingCharacters(in: .whitespacesAndNewlines),
                detail: Self.day($0.date), symbol: "doc.on.clipboard", action: .paste($0)
            )
        }
    }

    /// What comes next before what is over, the latest of those first.
    private var upcomingFirst: [CalendarEvent] {
        let now = Date()
        let events = services.calendar.events
        return events.filter { $0.end > now }.sorted { $0.start < $1.start }
            + events.filter { $0.end <= now }.sorted { $0.start > $1.start }
    }

    private static func day(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated).day())
    }

    /// Enter or a click (spec SF-6).
    func run(_ result: SearchResult) {
        switch result.action {
        case .app(let path):
            actions.close()
            NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path), configuration: NSWorkspace.OpenConfiguration())
        case .file(let url):
            actions.close()
            NSWorkspace.shared.open(url)
        case .settings(let tab):
            actions.showSettings(tab)
        case .module(let feature):
            actions.open(feature)
        case .paste(let item):
            // The app in front gets the keyboard back first, as in the Clipboard module.
            actions.close()
            let store = services.clipboard
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { store.paste(item) }
        case .note(let id):
            actions.open(.notes)
            services.notes.selectNote(id)
        case .reminders:
            actions.open(.reminders)
        case .day(let date):
            actions.open(.calendar)
            // The calendar comes into view on today; then the event's day.
            let calendar = services.calendar
            DispatchQueue.main.async { calendar.selectedDay = Calendar.current.startOfDay(for: date) }
        case .shortcut(let shortcut):
            actions.close()
            AppleShortcutsStore.shared.run(shortcut)
        case .chat(let id):
            actions.open(.claudeChat)
            services.chat.select(id)
        }
    }
}

/// A result: its icon, its name and where or when it is.
struct SearchRow: View {
    let result: SearchResult
    let isSelected: Bool
    let open: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: open) {
            HStack(spacing: 8) {
                icon.frame(width: 20, height: 20)
                Text(result.title.split(whereSeparator: \.isNewline).first.map(String.init) ?? result.title)
                    .font(.notch(size: 12.5, weight: .medium))
                    .foregroundStyle(.white)
                Spacer(minLength: 8)
                Text(result.detail)
                    .font(.notch(size: 11))
                    .foregroundStyle(Color.white.level(0.5))
                    .truncationMode(.head)
            }
            .lineLimit(1)
            .padding(.horizontal, 8)
            .frame(height: 28)
            .background(
                RoundedRectangle(cornerRadius: AppleStyle.corner(7), style: .continuous)
                    .fill(isSelected ? Theme.selectedFill : isHovered ? Theme.fill : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder private var icon: some View {
        switch result.action {
        case .app(let path): Image(nsImage: NSWorkspace.shared.icon(forFile: path)).resizable()
        case .file(let url): Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable()
        default: Image(symbol: result.symbol).font(.notch(size: 12)).foregroundStyle(Color.white.level(0.7))
        }
    }
}

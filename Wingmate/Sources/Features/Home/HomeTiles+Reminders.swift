import SwiftUI

/// What a Reminders list tile shows: the due ones, today's, or the picked list's tasks (spec HT-76).
enum ReminderTilePage: Hashable, Sendable {
    case upcoming
    case today
    case tasks

    var title: String {
        switch self {
        case .upcoming: "Upcoming"
        case .today: "Today"
        case .tasks: "Tasks"
        }
    }
}

/// The page of each Reminders tile, stepped by a sideways swipe over it (spec HT-76).
@MainActor
@Observable
final class ReminderTilePager {
    static let shared = ReminderTilePager()

    private(set) var pages: [HomeTile: Int] = [:]
    /// The paging tile under the pointer, and how many pages it has.
    var hovered: (tile: HomeTile, count: Int)?

    func page(of tile: HomeTile) -> Int { pages[tile] ?? 0 }

    /// One page on or back; false when the pointer is not over a paging tile or it is at its end.
    func step(by offset: Int) -> Bool {
        guard let hovered else { return false }
        let next = page(of: hovered.tile) + offset
        guard next >= 0, next < hovered.count else { return false }
        pages[hovered.tile] = next
        return true
    }

    func reset() {
        if !pages.isEmpty { pages = [:] }
    }
}

/// The Upcoming and Today tiles. Two rows tall they have two pages: the due reminders and the
/// picked list's tasks, as the module's two columns; a sideways swipe steps them (spec HT-76).
struct ReminderPagesTileContent: View {
    var store: RemindersStore
    let tile: HomeTile
    let size: TileSize
    var pager = ReminderTilePager.shared

    private var pages: [ReminderTilePage] {
        let first: ReminderTilePage = tile == .remindersToday ? .today : .upcoming
        return size.rows > 1 ? [first, .tasks] : [first]
    }

    var body: some View {
        let pages = pages
        let page = pages[min(pager.page(of: tile), pages.count - 1)]
        ReminderListTileContent(store: store, page: page, lines: size.lines, pages: pages)
            .id(page)
            .transition(.push(from: page == .tasks ? .trailing : .leading))
            .animation(Motion.quick, value: page)
            .onHover { inside in
                if inside, pages.count > 1 {
                    pager.hovered = (tile, pages.count)
                } else if pager.hovered?.tile == tile {
                    pager.hovered = nil
                }
            }
    }
}

/// Reminders with a tick to complete them (spec HT-7): the next ones with a due date, or today's.
struct ReminderListTileContent: View {
    var store: RemindersStore
    let page: ReminderTilePage
    let lines: Int
    /// The page dots and names, when the tile pages (spec HT-76).
    var pages: [ReminderTilePage] = []

    var body: some View {
        let items = page == .tasks ? Array(store.tasks.prefix(lines))
            : Array(Self.items(store.open, today: page == .today, now: Date()).prefix(lines))
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(page == .tasks ? store.selectedList?.title ?? "Tasks" : page.title)
                    .font(.notch(size: 10, weight: .medium)).foregroundStyle(.secondary).lineLimit(1)
                Spacer(minLength: 2)
                if pages.count > 1 {
                    HStack(spacing: 3) {
                        ForEach(pages, id: \.self) { shown in
                            Circle().fill(Color.white.opacity(shown == page ? 0.85 : 0.25)).frame(width: 4, height: 4)
                        }
                    }
                }
            }
            if items.isEmpty {
                Text(page == .tasks ? "No open tasks" : "Nothing due").font(.notch(size: 11)).foregroundStyle(.secondary)
            }
            ForEach(items) { item in
                TileRow(text: item.title, note: item.due.map { Self.dueText($0, hasTime: item.dueHasTime) }) {
                    Button { store.complete(item) } label: {
                        // The list's colour, as in the module (spec HT-50).
                        Image(systemName: "circle").font(.system(size: 11))
                            .foregroundStyle(store.list(for: item)?.color.color ?? Theme.blue)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Complete \(item.title)")
                }
                .foregroundStyle((item.due ?? .distantFuture) < Date() ? Theme.red : .white)
            }
            Spacer(minLength: 0)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    /// Upcoming: everything with a due date, soonest first. Today: due today or before.
    static func items(_ open: [ReminderItem], today: Bool, now: Date, calendar: Calendar = .current) -> [ReminderItem] {
        let dated = open.filter { $0.due != nil }.sorted { ($0.due ?? now) < ($1.due ?? now) }
        guard today else { return dated }
        let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
        return dated.filter { ($0.due ?? end) < end }
    }

    static func dueText(_ due: Date, hasTime: Bool) -> String {
        if Calendar.current.isDateInToday(due) { return hasTime ? due.formatted(date: .omitted, time: .shortened) : "Today" }
        return due.formatted(.dateTime.month(.abbreviated).day())
    }
}

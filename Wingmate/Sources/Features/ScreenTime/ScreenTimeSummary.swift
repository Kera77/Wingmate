import Foundation

/// What the tab looks at (spec SY-23).
enum ScreenTimePeriod: String, CaseIterable, Sendable {
    case today, yesterday, week

    var title: String {
        switch self {
        case .today: "Today"
        case .yesterday: "Yesterday"
        case .week: "7 days"
        }
    }

    /// The days it covers, today included in the week.
    func interval(now: Date, calendar: Calendar = .current) -> DateInterval {
        let today = calendar.startOfDay(for: now)
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: today) ?? today }
        return switch self {
        case .today: DateInterval(start: today, end: day(1))
        case .yesterday: DateInterval(start: day(-1), end: today)
        case .week: DateInterval(start: day(-6), end: day(1))
        }
    }
}

/// The records of one period added up (spec SY-23, SY-24).
struct ScreenTimeSummary: Equatable, Sendable {
    /// An app's bundle id, a website or a category, with its seconds or notifications.
    struct Entry: Equatable, Sendable, Identifiable {
        let id: String
        let amount: Double
    }

    /// Per hour for a day, per day for the week.
    struct Bar: Equatable, Sendable, Identifiable {
        let start: Date
        let seconds: Double
        var id: Date { start }
    }

    var total: Double = 0
    var bars: [Bar] = []
    var apps: [Entry] = []
    var websites: [Entry] = []
    var categories: [Entry] = []
    var notifications: [Entry] = []
    /// nil: not recorded, so not shown (spec SY-24).
    var pickups: Int?
    var notificationCount: Int?
    var firstPickup: Date?
    var longestSession: TimeInterval?

    init() {}

    init(_ records: ScreenTimeRecords, period: ScreenTimePeriod, now: Date, calendar: Calendar = .current) {
        let interval = period.interval(now: now, calendar: calendar)
        func isIn(_ date: Date) -> Bool { interval.start <= date && date < interval.end }
        let blocks = records.blocks.filter { isIn($0.start) }
        total = blocks.reduce(0) { $0 + $1.seconds }
        let unit: Calendar.Component = period == .week ? .day : .hour
        let spent = Dictionary(grouping: blocks) { calendar.dateInterval(of: unit, for: $0.start)?.start ?? $0.start }
            .mapValues { $0.reduce(0) { $0 + $1.seconds } }
        var start = interval.start
        while start < interval.end {
            bars.append(Bar(start: start, seconds: spent[start] ?? 0))
            guard let next = calendar.date(byAdding: unit, value: 1, to: start) else { break }
            start = next
        }
        let timed = records.timed.filter { isIn($0.start) }
        apps = Self.ranked(timed.compactMap { item in item.app.map { ($0, item.seconds) } })
        websites = Self.ranked(timed.compactMap { item in item.website.map { ($0, item.seconds) } })
        categories = Self.ranked(records.categories.filter { isIn($0.start) }.map { (Self.categoryName($0.identifier), $0.seconds) })
        if let counted = records.counted?.filter({ isIn($0.start) }) {
            notifications = Self.ranked(counted.map { ($0.app, Double($0.notifications)) })
            notificationCount = counted.reduce(0) { $0 + $1.notifications }
            pickups = counted.reduce(0) { $0 + $1.pickups } + blocks.reduce(0) { $0 + $1.loosePickups }
        }
        // Of a whole week the first pickup says nothing.
        if period != .week { firstPickup = blocks.compactMap(\.firstPickup).filter(isIn).min() }
        longestSession = blocks.map(\.longestSession).max().flatMap { $0 > 0 ? $0 : nil }
    }

    /// The days of the week with any use, for the average (spec SY-23).
    var usedDays: Int { max(bars.filter { $0.seconds > 0 }.count, 1) }

    private static func ranked(_ items: [(String, Double)]) -> [Entry] {
        Dictionary(items, uniquingKeysWith: +)
            .filter { !$0.key.isEmpty && $0.value > 0 }
            .map { Entry(id: $0.key, amount: $0.value) }
            .sorted { $0.amount == $1.amount ? $0.id < $1.id : $0.amount > $1.amount }
    }

    /// Apple's category ids, by System Settings' names.
    private static let categoryNames = [
        "DH1001": "Games", "DH1002": "Social", "DH1003": "Entertainment", "DH1004": "Creativity",
        "DH1005": "Productivity & Finance", "DH1006": "Education", "DH1007": "Information & Reading",
        "DH1008": "Health & Fitness", "DH1010": "Utilities", "DH1011": "Shopping & Food", "DH1012": "Travel"
    ]

    /// An unknown category counts as Other.
    static func categoryName(_ identifier: String) -> String {
        categoryNames[identifier] ?? (identifier.hasPrefix("system") ? "System" : "Other")
    }

    /// "2h 5m", "12m", "<1m".
    static func time(_ seconds: Double) -> String {
        let minutes = Int(seconds / 60)
        if minutes < 1 { return seconds > 0 ? "<1m" : "0m" }
        return minutes < 60 ? "\(minutes)m" : "\(minutes / 60)h \(minutes % 60)m"
    }
}

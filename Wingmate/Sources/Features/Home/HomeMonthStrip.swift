import SwiftUI

/// The 1×2 Month tile: the month's name on the left, the grid beside it, its rows and letters as
/// tall as the tile allows, so it never grows past its tile (spec HT-52, HT-56).
struct HomeMonthStrip: View {
    var calendar: CalendarService
    var pager: MonthTilePager

    var body: some View {
        let month = pager.month()
        let days = HomeMonthGrid.cells(of: month)
        let weeks = stride(from: 0, to: days.count, by: 7).map { Array(days[$0..<min($0 + 7, days.count)]) }
        let today = Calendar.current.startOfDay(for: Date())
        GeometryReader { proxy in
            let row = proxy.size.height / CGFloat(weeks.count + 1)
            let font = min(10, max(6, row * 0.72))
            HStack(alignment: .top, spacing: 8) {
                title(month, width: proxy.size.width * 0.24)
                VStack(spacing: 0) {
                    line(HomeMonthGrid.weekdayLetters().map { .letter($0) }, today: today, font: font - 1, height: row)
                    ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                        line(week.map { $0.map(Cell.day) ?? .empty } + Array(repeating: .empty, count: 7 - week.count),
                             today: today, font: font, height: row)
                    }
                }
            }
        }
        .clipped()
        .onHover { pager.isHovered = $0 }
        .onAppear { calendar.ensureLoaded(month: month) }
        .onChange(of: pager.offset) { _, _ in calendar.ensureLoaded(month: pager.month()) }
    }

    private enum Cell {
        case letter(String), day(Date), empty
    }

    private func title(_ month: Date, width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(month, format: .dateTime.month(.wide))
                .font(.notch(size: 11, weight: .semibold))
                .foregroundStyle(pager.offset == 0 ? Theme.red : .white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if !HomeMonthGrid.isThisYear(month) {
                Text(month, format: .dateTime.year())
                    .font(.notch(size: 10))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if pager.offset != 0 {
                Button("Today") { withAnimation(Motion.quick) { pager.reset() } }
                    .buttonStyle(.plain)
                    .font(.notch(size: 10, weight: .medium))
                    .foregroundStyle(Theme.blue)
            }
        }
        .frame(width: width, alignment: .leading)
        .frame(maxHeight: .infinity, alignment: .topLeading)
    }

    private func line(_ cells: [Cell], today: Date, font: CGFloat, height: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(cells.enumerated()), id: \.offset) { _, cell in
                Group {
                    switch cell {
                    case .letter(let letter):
                        Text(letter).font(.notch(size: font, weight: .medium)).foregroundStyle(.secondary)
                    case .day(let day):
                        let hasEvents = (calendar.dayCounts[day] ?? 0) > 0
                        Text(day, format: .dateTime.day())
                            .font(.notch(size: font, weight: day == today ? .bold : .regular))
                            .monospacedDigit()
                            .frame(width: (height * 0.92).whole, height: (height * 0.92).whole)
                            .background(Circle().fill(day == today ? Theme.red : .clear))
                            .opacity(hasEvents || day == today ? 1 : 0.75)
                    case .empty:
                        Color.clear
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: height)
    }
}

/// A month: today in blue, a dot under days with events; a swipe over it pages the months (spec HT-18).
struct HomeMonthGrid: View {
    var calendar: CalendarService
    var pager: MonthTilePager
    let compact: Bool
    /// The Month tile: the weeks share the whole tile, the numbers grow with it (spec HT-92).
    var fills = false

    var body: some View {
        if compact {
            HomeMonthStrip(calendar: calendar, pager: pager)
        } else if fills {
            GeometryReader { proxy in filling(in: proxy.size) }
        } else {
            full
        }
    }

    /// Header, weekday letters and weeks spread evenly over the height (spec HT-92).
    private func filling(in size: CGSize) -> some View {
        let month = pager.month()
        let days = Self.cells(of: month)
        let weeks = stride(from: 0, to: days.count, by: 7).map { Array(days[$0..<min($0 + 7, days.count)]) }
        let today = Calendar.current.startOfDay(for: Date())
        let rowHeight = (size.height - 18) / CGFloat(weeks.count + 1)
        let font = min(max(rowHeight * 0.5, 10), 15)
        return VStack(alignment: .leading, spacing: 0) {
            header(month, size: font + 1)
                .frame(height: 18, alignment: .top)
            HStack(spacing: 0) {
                ForEach(Self.weekdayLetters(), id: \.self) { letter in
                    Text(letter).font(.notch(size: font - 2, weight: .medium)).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { index in
                        dayCell(index < week.count ? week[index] : nil, today: today, font: font)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
        .onHover { pager.isHovered = $0 }
        .onAppear { calendar.ensureLoaded(month: month) }
        .onChange(of: pager.offset) { _, _ in calendar.ensureLoaded(month: pager.month()) }
    }

    private func header(_ month: Date, size: CGFloat) -> some View {
        HStack(spacing: 4) {
            Text(month, format: Self.isThisYear(month) ? .dateTime.month(.wide) : .dateTime.month(.abbreviated).year())
                .font(.notch(size: size, weight: .semibold))
                .foregroundStyle(pager.offset == 0 ? Theme.red : .white)
                .lineLimit(1)
            Spacer(minLength: 0)
            if pager.offset != 0 {
                Button("Today") { withAnimation(Motion.quick) { pager.reset() } }
                    .buttonStyle(.plain)
                    .font(.notch(size: 10, weight: .medium))
                    .foregroundStyle(Theme.blue)
            }
        }
    }

    @ViewBuilder private var full: some View {
        let month = pager.month()
        let days = Self.cells(of: month)
        let today = Calendar.current.startOfDay(for: Date())
        let font: CGFloat = compact ? 7.5 : 10
        VStack(alignment: .leading, spacing: compact ? 1 : 3) {
            HStack(spacing: 4) {
                Text(month, format: Self.isThisYear(month) ? .dateTime.month(.wide) : .dateTime.month(.abbreviated).year())
                    .font(.notch(size: compact ? 9 : 11, weight: .semibold))
                    .foregroundStyle(pager.offset == 0 ? Theme.red : .white)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if pager.offset != 0 {
                    Button("Today") { withAnimation(Motion.quick) { pager.reset() } }
                        .buttonStyle(.plain)
                        .font(.notch(size: compact ? 8 : 10, weight: .medium))
                        .foregroundStyle(Theme.blue)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: compact ? 0 : 2) {
                ForEach(Self.weekdayLetters(), id: \.self) { letter in
                    Text(letter).font(.notch(size: font - 1, weight: .medium)).foregroundStyle(.secondary)
                }
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    dayCell(day, today: today, font: font)
                }
            }
        }
        .onHover { pager.isHovered = $0 }
        .onAppear { calendar.ensureLoaded(month: month) }
        .onChange(of: pager.offset) { _, _ in calendar.ensureLoaded(month: pager.month()) }
    }

    @ViewBuilder
    private func dayCell(_ day: Date?, today: Date, font: CGFloat) -> some View {
        if let day {
            let hasEvents = (calendar.dayCounts[day] ?? 0) > 0
            Text(day, format: .dateTime.day())
                .font(.notch(size: font, weight: day == today ? .bold : .regular))
                .monospacedDigit()
                .frame(maxWidth: .infinity)
                .padding(.vertical, compact ? 0 : 1)
                .background(Circle().fill(day == today ? Theme.red : .clear).padding(compact ? -1 : 0))
                .overlay(alignment: .bottom) {
                    if hasEvents, !compact {
                        Circle().fill(Color.white.opacity(0.6)).frame(width: 3, height: 3).offset(y: 3)
                    }
                }
                .opacity(hasEvents || !compact ? 1 : 0.75)
        } else {
            Text(" ").font(.notch(size: font))
        }
    }

    static func isThisYear(_ date: Date) -> Bool {
        Calendar.current.isDate(date, equalTo: Date(), toGranularity: .year)
    }

    /// The month's days in weeks, with empty cells before the first day.
    static func cells(of month: Date, calendar: Calendar = .current) -> [Date?] {
        guard let range = calendar.range(of: .day, in: .month, for: month) else { return [] }
        let weekday = calendar.component(.weekday, from: month)
        let leading = (weekday - calendar.firstWeekday + 7) % 7
        let days: [Date?] = range.compactMap { calendar.date(byAdding: .day, value: $0 - 1, to: month) }
        return Array(repeating: nil, count: leading) + days
    }

    static func weekdayLetters(calendar: Calendar = .current) -> [String] {
        let letters = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        // Two days may share a letter: made unique for the grid's ids by a trailing space.
        return (0..<7).map { letters[(first + $0) % 7] + String(repeating: " ", count: $0) }
    }
}

/// The Month tile's page: months from now, stepped by a swipe over the tile (spec HT-18).
@MainActor
@Observable
final class MonthTilePager {
    static let shared = MonthTilePager()

    private(set) var offset = 0
    /// The pointer is over a Month or Calendar tile: a sideways swipe pages it, not the modules.
    var isHovered = false
    /// The pointer is over a day strip, the Days tile's or the Calendar's: a sideways swipe steps
    /// the days (spec HT-43, K-18).
    var isOverDays = false
    /// How far from today a swipe over the hovered strip may step: the Days tile's five days, the
    /// Day tile's two weeks (spec HT-46, HT-83).
    var daysSpan = DaysTileContent.span

    /// One month on or back; false when the pointer is not over the tile.
    func step(by months: Int) -> Bool {
        guard isHovered else { return false }
        offset += months
        return true
    }

    func reset() {
        if offset != 0 { offset = 0 }
    }

    /// The first day of the shown month.
    func month(now: Date = Date(), calendar: Calendar = .current) -> Date {
        let start = calendar.dateInterval(of: .month, for: now)?.start ?? now
        return calendar.date(byAdding: .month, value: offset, to: start) ?? start
    }
}

import SwiftUI

/// The Home's own and the Calendar's tiles (spec HT-14, HT-18, HT-27).
struct CalendarTileContent: View {
    let tile: HomeTile
    let services: HomeTileServices
    let size: TileSize

    var body: some View {
        switch tile {
        case .clock:
            ClockTileContent(size: size)
        case .worldClock:
            WorldClockTileContent(settings: .shared, isWide: size.columns > 1)
        case .today:
            TodayTileContent(services: services, isWide: size.columns > 2)
        case .month:
            // One row, two columns: the month without empty room (spec HT-52).
            HomeMonthGrid(calendar: services.calendar, pager: .shared, compact: size.rows < 2, fills: size.rows > 1)
        case .nextEvent:
            NextEventTileContent(calendar: services.calendar, size: size)
        case .week:
            WeekTileContent(calendar: services.calendar, showsEvents: size.rows > 1)
        case .agenda:
            AgendaTileContent(calendar: services.calendar, days: 7)
        case .days:
            DaysTileContent(calendar: services.calendar, size: size)
        case .day:
            DayTileContent(calendar: services.calendar)
        case .planner:
            PlannerTileContent(calendar: services.calendar, size: size)
        default:
            CalendarLargeTileContent(calendar: services.calendar, isWide: size.columns > size.rows)
        }
    }
}

private struct ClockTileContent: View {
    let size: TileSize

    private var isWide: Bool { size.columns > 1 }

    var body: some View {
        TimelineView(.everyMinute) { context in
            if size.rows > 1 {
                // Large: a clock face and the date (spec HT-58).
                VStack(spacing: 6) {
                    AnalogClockFace(date: context.date).frame(maxWidth: .infinity, maxHeight: .infinity)
                    Text(context.date, format: .dateTime.weekday(.wide).month(.wide).day())
                        .font(.notch(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            } else {
                digital(context.date)
            }
        }
    }

    private func digital(_ date: Date) -> some View {
        Group {
            VStack(alignment: .leading, spacing: 1) {
                Text(date, format: .dateTime.hour().minute())
                    .font(.notch(size: isWide ? 34 : 26, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(date, format: isWide ? .dateTime.weekday(.wide).month(.wide).day() : .dateTime.weekday().day())
                    .font(.notch(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

/// The time in another zone, and how far it is from here (spec HT-29).
private struct WorldClockTileContent: View {
    var settings: HomeTileSettings
    var isWide = false

    var body: some View {
        let zone = settings.worldClockTimeZone
        TimelineView(.everyMinute) { context in
            HStack(alignment: .bottom) {
                TileValueView(
                    title: Self.city(of: zone),
                    value: context.date.formatted(Date.FormatStyle(timeZone: zone).hour().minute()),
                    detail: Self.difference(zone, at: context.date)
                )
                if isWide {
                    Spacer(minLength: 6)
                    // Wide: the day there and the time here (spec HT-58).
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(context.date.formatted(Date.FormatStyle(timeZone: zone).weekday(.wide)))
                            .font(.notch(size: 11, weight: .medium))
                        Text("Here " + context.date.formatted(date: .omitted, time: .shortened))
                            .font(.notch(size: 10))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    static func city(of zone: TimeZone) -> String {
        (zone.identifier.split(separator: "/").last.map(String.init) ?? zone.identifier).replacingOccurrences(of: "_", with: " ")
    }

    static func difference(_ zone: TimeZone, at date: Date) -> String {
        let seconds = zone.secondsFromGMT(for: date) - TimeZone.current.secondsFromGMT(for: date)
        guard seconds != 0 else { return "Same time" }
        let hours = Double(seconds) / 3600
        let text = hours.rounded() == hours ? "\(Int(hours))" : String(format: "%.1f", hours)
        return (seconds > 0 ? "+" : "") + text + " h"
    }
}

/// The next event, with Join on the wide tile (spec HT-14).
private struct NextEventTileContent: View {
    var calendar: CalendarService
    let size: TileSize

    private var isWide: Bool { size.columns > 1 }

    var body: some View {
        TimelineView(.everyMinute) { context in
            if calendar.access != .granted {
                TileEmptyView(title: "Calendar", text: "Needs access")
            } else if size.rows > 1 {
                nextThree(at: context.date)
            } else if let event = calendar.events(on: context.date).first(where: { !$0.isAllDay && $0.end > context.date }) {
                HStack(alignment: .bottom) {
                    TileValueView(
                        title: event.title,
                        value: event.start.formatted(date: .omitted, time: .shortened),
                        detail: Self.countdown(to: event, now: context.date)
                    )
                    if isWide, event.meetingURL != nil {
                        Spacer(minLength: 4)
                        JoinButton { calendar.join(event) }
                            .help("Join")
                    }
                }
            } else {
                TileEmptyView(title: "Calendar", text: "Nothing more today")
            }
        }
    }

    /// Large: the next three events, Join on each online meeting (spec HT-58).
    @ViewBuilder
    private func nextThree(at now: Date) -> some View {
        let events = Array(calendar.events(on: now).filter { !$0.isAllDay && $0.end > now }.prefix(3))
        if let first = events.first {
            VStack(alignment: .leading, spacing: 6) {
                TileValueView(title: first.title, value: first.start.formatted(date: .omitted, time: .shortened),
                              detail: Self.countdown(to: first, now: now))
                ForEach(events.dropFirst()) { event in
                    HStack(spacing: 6) {
                        Capsule().fill(event.color.color).frame(width: 3, height: 12)
                        Text(event.start.formatted(date: .omitted, time: .shortened))
                            .font(.notch(size: 10, weight: .semibold)).monospacedDigit().foregroundStyle(.secondary)
                        Text(event.title).font(.notch(size: 11)).lineLimit(1)
                        Spacer(minLength: 2)
                        if event.meetingURL != nil { JoinButton { calendar.join(event) } }
                    }
                }
                Spacer(minLength: 0)
                if first.meetingURL != nil { JoinButton { calendar.join(first) } }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        } else {
            TileEmptyView(title: "Calendar", text: "Nothing more today")
        }
    }

    static func countdown(to event: CalendarEvent, now: Date) -> String {
        if event.isOngoing(at: now) { return "Now" }
        let minutes = Int((event.start.timeIntervalSince(now) / 60).rounded(.up))
        return minutes < 60 ? "in \(minutes) min" : "in \(minutes / 60) h \(minutes % 60) min"
    }
}

/// The week's seven days, a dot under the days with events.
private struct WeekTileContent: View {
    var calendar: CalendarService
    /// Two rows tall: each day's first events under it (spec HT-58).
    var showsEvents = false

    var body: some View {
        let days = Self.days(of: Date())
        let today = Calendar.current.startOfDay(for: Date())
        HStack(alignment: .top, spacing: 2) {
            ForEach(days, id: \.self) { day in
                VStack(spacing: 2) {
                    Text(day, format: .dateTime.weekday(.narrow))
                        .font(.notch(size: 9, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text(day, format: .dateTime.day())
                        .font(.notch(size: 13, weight: .semibold, design: .rounded))
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(day == today ? Theme.blue : .clear))
                    if showsEvents {
                        dayEvents(day)
                    } else {
                        Circle()
                            .fill((calendar.dayCounts[day] ?? 0) > 0 ? Color.white.opacity(0.7) : .clear)
                            .frame(width: 4, height: 4)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: showsEvents ? .infinity : nil, alignment: .top)
            }
        }
        .frame(maxHeight: showsEvents ? .infinity : nil, alignment: .top)
    }

    /// Two rows tall: the day's events with time and title fill the column (spec HT-88).
    private func dayEvents(_ day: Date) -> some View {
        let events = calendar.events(on: day)
        return VStack(alignment: .leading, spacing: 2) {
            ForEach(events.prefix(5)) { event in
                VStack(alignment: .leading, spacing: 0) {
                    if !event.isAllDay {
                        Text(event.start.formatted(.dateTime.hour().minute()))
                            .font(.notch(size: 7.5, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    Text(event.title)
                        .font(.notch(size: 8.5, weight: .medium))
                        .lineLimit(event.isAllDay ? 2 : 1)
                }
                .padding(.horizontal, 3)
                .padding(.vertical, 1.5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 3).fill(event.color.color.opacity(0.45)))
            }
            if events.count > 5 {
                Text("+\(events.count - 5)").font(.notch(size: 8)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 2)
        .frame(maxHeight: .infinity, alignment: .top)
        .clipped()
    }

    static func days(of date: Date, calendar: Calendar = .current) -> [Date] {
        let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }
}

/// The rest of today's events, all of them: the list scrolls in the tile, and at its end the
/// Home scrolls on (spec HT-55). The Agenda tile goes on with the next days, so it is never
/// half empty (spec HT-89).
struct AgendaTileContent: View {
    var calendar: CalendarService
    /// Today only, or today and the days after it.
    var days = 1

    var body: some View {
        TimelineView(.everyMinute) { context in
            let sections = Self.sections(calendar: calendar, now: context.date, days: days)
            if calendar.access != .granted {
                TileEmptyView(title: "Today", text: "Needs access")
            } else if sections.isEmpty {
                TileEmptyView(title: "Today", text: days > 1 ? "Nothing this week" : "Nothing more today")
            } else {
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(sections, id: \.day) { section in
                            Text(Self.title(of: section.day, now: context.date))
                                .font(.notch(size: 10, weight: .medium)).foregroundStyle(.secondary)
                                .padding(.top, section.day == sections.first?.day ? 0 : 4)
                            ForEach(section.events) { event in
                                TileRow(
                                    text: event.title,
                                    note: event.isAllDay ? nil : event.start.formatted(date: .omitted, time: .shortened)
                                ) {
                                    Capsule().fill(event.color.color).frame(width: 3, height: 12)
                                }
                            }
                        }
                    }
                    .scrollHandoff()
                }
                .scrollIndicators(.never)
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .onAppear {
            // The week ahead may reach into next month.
            if days > 1, let next = Calendar.current.date(byAdding: .day, value: days, to: Date()) {
                calendar.ensureLoaded(month: Calendar.current.dateInterval(of: .month, for: next)?.start ?? next)
            }
        }
    }

    /// Today's events still to come, then each later day's, the days without events left out.
    static func sections(calendar: CalendarService, now: Date, days: Int) -> [(day: Date, events: [CalendarEvent])] {
        let today = Calendar.current.startOfDay(for: now)
        return (0..<max(days, 1)).compactMap { offset in
            guard let day = Calendar.current.date(byAdding: .day, value: offset, to: today) else { return nil }
            let events = calendar.events(on: day).filter { offset > 0 || $0.end > now }
            return events.isEmpty ? nil : (day, events)
        }
    }

    static func title(of day: Date, now: Date) -> String {
        if Calendar.current.isDate(day, inSameDayAs: now) { return "Today" }
        if Calendar.current.isDateInTomorrow(day) { return "Tomorrow" }
        return day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
    }
}

/// The month and today's events: 2×3 side by side, 3×2 one above the other (spec HT-14). It stays
/// inside its tile: a compact month when the full one does not fit (spec HT-54).
private struct CalendarLargeTileContent: View {
    var calendar: CalendarService
    let isWide: Bool

    var body: some View {
        Group {
            if isWide {
                HStack(alignment: .top, spacing: 10) {
                    month
                    AgendaTileContent(calendar: calendar)
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    month
                    AgendaTileContent(calendar: calendar)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .clipped()
    }

    private var month: some View {
        ViewThatFits(in: .vertical) {
            HomeMonthGrid(calendar: calendar, pager: .shared, compact: false)
            HomeMonthGrid(calendar: calendar, pager: .shared, compact: true)
        }
        .layoutPriority(1)
    }
}

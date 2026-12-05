import SwiftUI

/// Today at a glance, side by side: the meetings, what is due today and the weather (spec MD-1…MD-4).
struct MyDayView: View {
    var calendar: CalendarService
    var reminders: RemindersStore
    var weather = WeatherService.shared
    var open: (FeatureID) -> Void

    var body: some View {
        TimelineView(.everyMinute) { context in
            HStack(alignment: .top, spacing: 16) {
                column("Meetings", symbol: "calendar", feature: .calendar) { meetings(now: context.date) }
                column("Due today", symbol: "checklist", feature: .reminders) { tasks(now: context.date) }
                column("Weather", symbol: weatherSymbol, feature: .weather) { weatherColumn(now: context.date) }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .onAppear {
            reminders.activate()
            weather.refreshIfStale()
        }
    }

    /// A title that opens the module, and its own scrolling list (spec MD-8).
    private func column(_ title: String, symbol: String, feature: FeatureID, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { open(feature) } label: {
                Label(title, systemImage: symbol)
                    .font(.notch(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 6) { content() }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .scrollHandoff()
            }
            .scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.notch(size: 11)).foregroundStyle(.secondary)
    }

    // MARK: - Meetings (spec MD-2)

    @ViewBuilder
    private func meetings(now: Date) -> some View {
        let events = MyDay.meetings(calendar.events(on: now))
        if calendar.access != .granted {
            note("Calendar needs access")
        } else if events.isEmpty {
            note("No meetings today")
        } else {
            ForEach(events) { event in
                let ended = event.hasEnded(at: now)
                HStack(spacing: 6) {
                    Capsule().fill(event.color.color).frame(width: 3, height: 26)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(event.title)
                            .font(.notch(size: 12, weight: event.isOngoing(at: now) ? .bold : .medium))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(Self.time(event))
                            .font(.notch(size: 10.5))
                            .monospacedDigit()
                            .foregroundStyle(event.isOngoing(at: now) ? Theme.blue : .secondary)
                    }
                    Spacer(minLength: 4)
                    if event.meetingURL != nil, !ended {
                        Button("Join") { calendar.join(event) }
                            .font(.notch(size: 11, weight: .semibold))
                            .buttonStyle(.notch)
                    }
                }
                .opacity(ended ? 0.45 : 1)
            }
        }
    }

    private static func time(_ event: CalendarEvent) -> String {
        event.start.formatted(date: .omitted, time: .shortened) + "–" + event.end.formatted(date: .omitted, time: .shortened)
    }

    // MARK: - Tasks (spec MD-3)

    @ViewBuilder
    private func tasks(now: Date) -> some View {
        let due = MyDay.tasks(reminders.open, now: now)
        if reminders.access != .granted {
            note("Reminders needs access")
        } else if due.timed.isEmpty, due.other.isEmpty {
            note("Nothing due today")
        } else {
            if due.timed.isEmpty { note("Nothing with a time today") }
            ForEach(due.timed) { task(row: $0, now: now) }
            ForEach(due.other) { task(row: $0, now: now).opacity(0.55) }
        }
    }

    private func task(row item: ReminderItem, now: Date) -> some View {
        TileCheckRow(
            text: item.title, note: item.due.map { ReminderListTileContent.dueText($0, hasTime: item.dueHasTime) },
            color: reminders.list(for: item)?.color.color ?? Theme.blue, isOverdue: item.isOverdue(at: now)
        ) { reminders.complete(item) }
    }

    // MARK: - Weather (spec MD-4)

    private var weatherSymbol: String {
        weather.forecast.map { WeatherCode.symbol($0.now.code, isDay: $0.now.isDay) } ?? "cloud.sun"
    }

    @ViewBuilder
    private func weatherColumn(now: Date) -> some View {
        if !weather.settings.isOn {
            note("Weather is off")
            Button("Turn on") { weather.settings.isOn = true }
                .font(.notch(size: 11, weight: .semibold))
                .buttonStyle(.notch)
        } else if let forecast = weather.forecast {
            HStack(spacing: 8) {
                Image(systemName: weatherSymbol).symbolRenderingMode(.multicolor).font(.system(size: 26))
                VStack(alignment: .leading, spacing: 1) {
                    Text(WeatherService.degrees(forecast.now.temperature)).font(.notch(size: 20, weight: .semibold)).foregroundStyle(.white)
                    Text(weather.placeName.isEmpty ? WeatherCode.text(forecast.now.code) : weather.placeName)
                        .font(.notch(size: 10.5)).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Text(WeatherCode.text(forecast.now.code)
                + (forecast.today.map { " · H \(WeatherService.degrees($0.high)) L \(WeatherService.degrees($0.low))" } ?? ""))
                .font(.notch(size: 11)).foregroundStyle(.white).lineLimit(2)
            if let (start, end) = MorningRain.window(in: forecast.hours, on: now) {
                Label("Rain likely \(start.formatted(date: .omitted, time: .shortened))–\(end.formatted(date: .omitted, time: .shortened))",
                      systemImage: "umbrella.fill")
                    .font(.notch(size: 11)).foregroundStyle(Theme.blue)
            }
            ForEach(MyDay.hoursLeft(forecast.hours, now: now)) { hour in
                HStack(spacing: 6) {
                    Text(hour.time.formatted(date: .omitted, time: .shortened)).monospacedDigit().foregroundStyle(.secondary)
                        .frame(width: 44, alignment: .leading)
                    Image(systemName: WeatherCode.symbol(hour.code, isDay: hour.isDay)).symbolRenderingMode(.multicolor).frame(width: 18)
                    Text(WeatherService.degrees(hour.temperature)).monospacedDigit().foregroundStyle(.white)
                    if hour.rainChance >= 20 { Text("\(hour.rainChance)%").foregroundStyle(Theme.blue) }
                }
                .font(.notch(size: 11))
            }
        } else {
            note(weather.status == .loading ? "Loading…" : "No weather yet")
        }
    }
}

/// What My Day lists (spec MD-2, MD-3, MD-4).
enum MyDay {
    /// Today's meetings with a time, in order; the all-day ones are left out.
    static func meetings(_ events: [CalendarEvent]) -> [CalendarEvent] {
        events.filter { !$0.isAllDay }.sorted { $0.start < $1.start }
    }

    /// Due today at a time, by time; then, dimmed, due today without a time and overdue from the days before.
    static func tasks(_ open: [ReminderItem], now: Date, calendar: Calendar = .current) -> (timed: [ReminderItem], other: [ReminderItem]) {
        let today = calendar.startOfDay(for: now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? now
        let dated = open.filter { $0.due != nil && !$0.isCompleted }.sorted { ($0.due ?? now) < ($1.due ?? now) }
        let timed = dated.filter { $0.dueHasTime && ($0.due ?? now) >= today && ($0.due ?? now) < tomorrow }
        let other = dated.filter { item in
            guard let due = item.due else { return false }
            return due < today || (!item.dueHasTime && due < tomorrow)
        }
        return (timed, other)
    }

    /// The rest of today's hours, from this one on.
    static func hoursLeft(_ hours: [WeatherForecast.Hour], now: Date, calendar: Calendar = .current) -> [WeatherForecast.Hour] {
        let thisHour = calendar.dateInterval(of: .hour, for: now)?.start ?? now
        return hours.filter { $0.time >= thisHour && calendar.isDate($0.time, inSameDayAs: now) }
    }
}

import SwiftUI

/// The next event, the weather now and the open reminders; each part opens its module (spec HT-27).
struct TodayTileContent: View {
    let services: HomeTileServices
    /// Two rows, three columns: the three parts side by side, each with more of its own (spec HT-58).
    var isWide = false
    @Environment(\.openTilePart) private var openPart

    var body: some View {
        if isWide {
            HStack(alignment: .top, spacing: 10) {
                column(.calendar, symbol: "calendar", lines: upcomingEvents)
                column(.weather, symbol: weatherSymbol, lines: [weather] + weatherDays)
                column(.reminders, symbol: "checklist", lines: openReminders)
            }
            .frame(maxHeight: .infinity, alignment: .top)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                part(.calendar, symbol: "calendar", text: nextEvent)
                part(.weather, symbol: weatherSymbol, text: weather)
                part(.reminders, symbol: "checklist", text: reminders)
                Spacer(minLength: 0)
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    private func column(_ feature: FeatureID, symbol: String, lines: [String]) -> some View {
        Button { openPart(.today, feature) } label: {
            VStack(alignment: .leading, spacing: 4) {
                Image(systemName: symbol).font(.system(size: 13))
                ForEach(Array(lines.prefix(5).enumerated()), id: \.offset) { index, line in
                    Text(line)
                        .font(.notch(size: index == 0 ? 12 : 10.5, weight: index == 0 ? .semibold : .regular))
                        .foregroundStyle(index == 0 ? .white : .secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var upcomingEvents: [String] {
        let now = Date()
        guard services.calendar.access == .granted else { return ["Calendar needs access"] }
        let events = services.calendar.events(on: now).filter { !$0.isAllDay && $0.end > now }
        guard !events.isEmpty else { return ["Nothing more today"] }
        return events.map { $0.start.formatted(date: .omitted, time: .shortened) + " " + $0.title }
    }

    private var weatherDays: [String] {
        guard let forecast = WeatherService.shared.forecast else { return [] }
        return forecast.days.dropFirst().prefix(3).map {
            $0.date.formatted(.dateTime.weekday()) + " " + WeatherService.degrees($0.low) + " – " + WeatherService.degrees($0.high)
        }
    }

    private var openReminders: [String] {
        let open = services.reminders.open
        guard !open.isEmpty else { return ["Nothing open"] }
        return ["\(open.count) open"] + open.prefix(4).map(\.title)
    }

    private func part(_ feature: FeatureID, symbol: String, text: String) -> some View {
        Button { openPart(.today, feature) } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 12)).frame(width: 18)
                Text(text).font(.notch(size: 12)).lineLimit(2).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var nextEvent: String {
        let now = Date()
        guard services.calendar.access == .granted else { return "Calendar needs access" }
        guard let event = services.calendar.events(on: now).first(where: { !$0.isAllDay && $0.end > now }) else {
            return "Nothing more today"
        }
        return event.start.formatted(date: .omitted, time: .shortened) + " · " + event.title
    }

    private var weatherSymbol: String {
        WeatherService.shared.forecast.map { WeatherCode.symbol($0.now.code, isDay: $0.now.isDay) } ?? "cloud.sun"
    }

    private var weather: String {
        guard let forecast = WeatherService.shared.forecast else { return "No weather loaded" }
        return WeatherService.degrees(forecast.now.temperature) + " · " + WeatherCode.text(forecast.now.code)
    }

    private var reminders: String {
        let open = services.reminders.open
        guard let first = open.first else { return "Nothing open" }
        return "\(open.count) open · \(first.title)"
    }
}

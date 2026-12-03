import SwiftUI

/// The hours a day's timeline spans: 8–20, wider for earlier or later events (spec K-14).
enum TimelineRange {
    static func hours(for events: [CalendarEvent], on day: Date, calendar: Calendar = .current) -> ClosedRange<Int> {
        let timed = events.filter { !$0.isAllDay }
        let starts = timed.map { max(calendar.component(.hour, from: max($0.start, calendar.startOfDay(for: day))), 0) }
        let ends = timed.map { event -> Int in
            let end = min(event.end, calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: day)) ?? event.end)
            let hour = calendar.component(.hour, from: end)
            return calendar.component(.minute, from: end) > 0 || hour == 0 ? min(hour + 1, 24) : hour
        }
        return min(8, starts.min() ?? 8)...max(20, ends.max() ?? 20)
    }

    /// The time dragged over between two places (0…1), in quarter hours, at least one (spec K-34).
    static func selection(
        from first: Double, to second: Double, in hours: ClosedRange<Int>, on day: Date, calendar: Calendar = .current
    ) -> DateInterval? {
        func quarter(_ place: Double) -> Int {
            hours.lowerBound * 4 + Int((min(max(place, 0), 1) * Double(hours.count - 1) * 4).rounded())
        }
        let start = min(quarter(first), quarter(second), hours.upperBound * 4 - 1)
        let length = max(abs(quarter(first) - quarter(second)), 1)
        return calendar.date(bySettingHour: start / 4, minute: start % 4 * 15, second: 0, of: day)
            .map { DateInterval(start: $0, duration: Double(length) * 900) }
    }

    /// Where a moment sits on the timeline, 0…1.
    static func position(of date: Date, in hours: ClosedRange<Int>, on day: Date, calendar: Calendar = .current) -> Double {
        let start = calendar.date(bySettingHour: hours.lowerBound, minute: 0, second: 0, of: day) ?? day
        let span = Double(hours.upperBound - hours.lowerBound) * 3600
        return min(max(date.timeIntervalSince(start) / span, 0), 1)
    }
}

/// The day on one line (spec K-14): events as coloured bars, the hours, a "now" line, and the
/// next meeting with a link highlighted; a click on it joins.
struct DayTimelineView: View {
    let events: [CalendarEvent]
    let day: Date
    let now: Date
    let join: (CalendarEvent) -> Void
    let book: (DateInterval) -> Void

    /// The time being dragged over (spec K-34).
    @State private var dragged: DateInterval?
    /// The bar under the pointer, whose name shows over the hours (spec K-14b).
    @State private var hovered: CalendarEvent?

    private var hours: ClosedRange<Int> { TimelineRange.hours(for: events, on: day) }

    private var nextMeeting: CalendarEvent? {
        events.filter { !$0.isAllDay && $0.meetingURL != nil && $0.end > now }.min { $0.start < $1.start }
    }

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: AppleStyle.corner(4)).fill(Color.white.level(0.06)).frame(height: 14).offset(y: 3)
                    .contentShape(Rectangle())
                    .gesture(bookingDrag(width: width))
                if let dragged = dragged ?? CalendarBooking.shared.draft?.interval { selection(dragged, width: width) }
                ForEach(events.filter { !$0.isAllDay }) { event in
                    bar(event, width: width)
                }
                ForEach(Array(stride(from: hours.lowerBound, through: hours.upperBound, by: 2)), id: \.self) { hour in
                    Text("\(hour)")
                        .font(.notch(size: 8, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(Color.white.level(0.4))
                        // An even box centred on a whole point: the hour starts on a pixel (spec D-40).
                        .frame(width: 20)
                        .sharpPosition(x: x(hour: hour, width: width), y: 26)
                }
                if Calendar.current.isDate(now, inSameDayAs: day) {
                    Rectangle()
                        .fill(Theme.red)
                        .frame(width: 2, height: 20)
                        .sharpOffset(x: TimelineRange.position(of: now, in: hours, on: day) * width - 1)
                }
                if let hovered {
                    nameBubble(hovered, width: width)
                }
            }
        }
        .frame(height: 32)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Today's timeline, \(events.count) events")
    }

    private func bookingDrag(width: Double) -> some Gesture {
        func interval(_ value: DragGesture.Value) -> DateInterval? {
            TimelineRange.selection(from: value.startLocation.x / width, to: value.location.x / width, in: hours, on: day)
        }
        return DragGesture(minimumDistance: 4)
            .onChanged { dragged = interval($0) }
            .onEnded { value in
                dragged = nil
                interval(value).map(book)
            }
    }

    private func selection(_ interval: DateInterval, width: Double) -> some View {
        let start = TimelineRange.position(of: interval.start, in: hours, on: day) * width
        let end = TimelineRange.position(of: interval.end, in: hours, on: day) * width
        return RoundedRectangle(cornerRadius: AppleStyle.corner(3), style: .continuous)
            .fill(CalendarStyle.accent.opacity(0.35))
            .stroke(CalendarStyle.accent, lineWidth: 1)
            .frame(width: max(end.rounded() - start.rounded(), 3), height: 14)
            .sharpOffset(x: start, y: 3)
            .allowsHitTesting(false)
    }

    private func x(hour: Int, width: Double) -> Double {
        Double(hour - hours.lowerBound) / Double(max(hours.upperBound - hours.lowerBound, 1)) * width
    }

    private func bar(_ event: CalendarEvent, width: Double) -> some View {
        let start = TimelineRange.position(of: event.start, in: hours, on: day) * width
        let end = TimelineRange.position(of: event.end, in: hours, on: day) * width
        let isNext = event.id == nextMeeting?.id
        return RoundedRectangle(cornerRadius: AppleStyle.corner(3), style: .continuous)
            .fill(event.color.color.opacity(event.hasEnded(at: now) ? 0.35 : 0.9))
            .overlay(RoundedRectangle(cornerRadius: AppleStyle.corner(3), style: .continuous)
                .stroke(Color.white, lineWidth: isNext ? 1.5 : 0))
            // Only the colour on the bar; the name shows on hover (spec K-14b).
            .frame(width: max(end.rounded() - start.rounded(), 3), height: 14)
            .contentShape(Rectangle())
            .onHover { inside in
                if inside {
                    hovered = event
                } else if hovered?.id == event.id {
                    hovered = nil
                }
            }
            .sharpOffset(x: start, y: 3)
            .onTapGesture { if event.meetingURL != nil { join(event) } }
            .accessibilityLabel(event.title)
    }

    /// The hovered meeting's name and time, over the hours under its bar, kept inside the line.
    private func nameBubble(_ event: CalendarEvent, width: Double) -> some View {
        let start = TimelineRange.position(of: event.start, in: hours, on: day) * width
        let end = TimelineRange.position(of: event.end, in: hours, on: day) * width
        let time = event.start.formatted(date: .omitted, time: .shortened) + "–" + event.end.formatted(date: .omitted, time: .shortened)
        let bubbleWidth = min(width, 240)
        let center = min(max((start + end) / 2, bubbleWidth / 2), width - bubbleWidth / 2)
        return HStack(spacing: 4) {
            Circle().fill(event.color.color).frame(width: 6, height: 6)
            Text(event.title)
                .font(.notch(size: 10, weight: .semibold))
                .lineLimit(1)
                .truncationMode(.tail)
            Text(time)
                .font(.notch(size: 9, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(.white.level(0.6))
                .fixedSize()
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 6)
        .frame(height: 14)
        .background(Capsule().fill(Color(white: 0.16)))
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: bubbleWidth)
        .sharpPosition(x: center, y: 26)
        .allowsHitTesting(false)
        .transition(.opacity)
    }
}

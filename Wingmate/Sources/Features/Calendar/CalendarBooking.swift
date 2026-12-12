import EventKit
import Observation

/// The time being blocked in the open Calendar module, and the one just saved (spec K-32…K-37).
@MainActor
@Observable
final class CalendarBooking {
    static let shared = CalendarBooking()

    struct Draft: Equatable {
        var title = ""
        var start: Date
        var minutes: Int

        var interval: DateInterval { DateInterval(start: start, duration: Double(minutes) * 60) }
    }

    var draft: Draft? {
        didSet { if draft == nil || oldValue == nil { error = nil } }
    }
    fileprivate(set) var saved: EKEvent?
    fileprivate(set) var error: String?

    private static let calendarKey = "bookingCalendar"
    /// The calendar new blocks go to (spec K-35).
    var calendarID = UserDefaults.standard.string(forKey: calendarKey) {
        didSet { UserDefaults.standard.set(calendarID, forKey: Self.calendarKey) }
    }

    /// The first free half hour: from now today, from 9:00 on other days (spec K-33).
    nonisolated static func freeStart(on day: Date, events: [CalendarEvent], now: Date, calendar: Calendar = .current) -> Date {
        let half: TimeInterval = 1800
        let dayStart = calendar.startOfDay(for: day)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(86400)
        let last = dayEnd.addingTimeInterval(-half)
        let nine = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day) ?? dayStart
        let next = dayStart.addingTimeInterval((now.timeIntervalSince(dayStart) / half).rounded(.up) * half)
        let first = min(calendar.isDate(now, inSameDayAs: day) ? next : nine, last)
        return stride(from: first, through: last, by: half)
            .first { overlap(DateInterval(start: $0, duration: half), in: events) == nil } ?? first
    }

    /// A timed event at the same time (spec K-33).
    nonisolated static func overlap(_ interval: DateInterval, in events: [CalendarEvent]) -> CalendarEvent? {
        events.first { !$0.isAllDay && $0.start < interval.end && interval.start < $0.end }
    }
}

extension CalendarService {
    var calendars: [EKCalendar] {
        guard access == .granted else { return [] }
        return store.calendars(for: .event).sorted { ($0.source.title, $0.title) < ($1.source.title, $1.title) }
    }

    var writableCalendars: [EKCalendar] { calendars.filter(\.allowsContentModifications) }

    /// The chosen calendar, while it still exists and can be written (spec K-35).
    var bookingCalendar: EKCalendar? {
        writableCalendars.first { $0.calendarIdentifier == CalendarBooking.shared.calendarID }
    }

    /// Opens the form with the dragged time, or the day's first free half hour.
    func startBooking(_ interval: DateInterval? = nil) {
        let booking = CalendarBooking.shared
        let start = interval?.start ?? CalendarBooking.freeStart(on: selectedDay, events: events(on: selectedDay), now: Date())
        booking.saved = nil
        booking.draft = .init(
            title: booking.draft?.title ?? "", start: start, minutes: interval.map { Int($0.duration / 60) } ?? 30
        )
    }

    func saveBooking() {
        let booking = CalendarBooking.shared
        guard let draft = booking.draft, let calendar = bookingCalendar else { return }
        let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let event = EKEvent(eventStore: store)
        event.calendar = calendar
        event.title = title.isEmpty ? "Busy" : title
        event.startDate = draft.interval.start
        event.endDate = draft.interval.end
        if calendar.supportedEventAvailabilities.contains(.busy) { event.availability = .busy }
        do {
            try store.save(event, span: .thisEvent, commit: true)
        } catch {
            booking.error = error.localizedDescription
            return
        }
        booking.draft = nil
        booking.saved = event
        fetch()
        Task {
            try? await Task.sleep(for: .seconds(8))
            if booking.saved === event { booking.saved = nil }
        }
    }

    func undoBooking() {
        let booking = CalendarBooking.shared
        guard let event = booking.saved else { return }
        do {
            try store.remove(event, span: .thisEvent, commit: true)
            booking.saved = nil
        } catch {
            booking.error = "Couldn't undo: \(error.localizedDescription)"
        }
        fetch()
    }
}

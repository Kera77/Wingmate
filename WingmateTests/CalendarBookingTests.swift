import Foundation
import Testing
@testable import Wingmate

struct CalendarBookingTests {
    private let day = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: 1_796_040_000))

    private func at(_ hour: Int, _ minute: Int = 0) -> Date {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }

    private func event(_ start: Date, _ end: Date, allDay: Bool = false) -> CalendarEvent {
        CalendarEvent(id: "e", title: "e", start: start, end: end, isAllDay: allDay, color: .fallback, meetingURL: nil)
    }

    @Test func startsAtTheFirstFreeHalfHour() {
        let busy = [event(at(10), at(11)), event(day, at(23, 59), allDay: true)]
        #expect(CalendarBooking.freeStart(on: day, events: busy, now: at(9, 40)) == at(11))
        #expect(CalendarBooking.freeStart(on: day, events: [], now: at(23, 50)) == at(23, 30))
        let yesterday = day.addingTimeInterval(-86400)
        #expect(CalendarBooking.freeStart(on: day, events: [event(at(9), at(9, 30))], now: yesterday) == at(9, 30))
    }

    @Test func touchingEventsDoNotOverlap() {
        let slot = DateInterval(start: at(10), end: at(11))
        #expect(CalendarBooking.overlap(slot, in: [event(at(9), at(10)), event(at(11), at(12))]) == nil)
        #expect(CalendarBooking.overlap(slot, in: [event(at(10, 30), at(12))]) != nil)
    }

    @Test func dragSelectsQuarterHoursEitherWay() {
        let hours = 8...20
        let expected = DateInterval(start: at(11), end: at(14))
        #expect(TimelineRange.selection(from: 0.25, to: 0.5, in: hours, on: day) == expected)
        #expect(TimelineRange.selection(from: 0.5, to: 0.251, in: hours, on: day) == expected)
        #expect(TimelineRange.selection(from: 1, to: 1.2, in: hours, on: day) == DateInterval(start: at(19, 45), end: at(20)))
    }
}

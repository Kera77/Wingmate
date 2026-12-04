import EventKit
import SwiftUI

/// The form that blocks time, then the saved time with Undo (spec K-32, K-36).
struct BookingBar: View {
    var service: CalendarService
    private let booking = CalendarBooking.shared

    init(service: CalendarService) {
        self.service = service
    }

    var body: some View {
        if booking.draft != nil {
            BookingForm(service: service, booking: booking)
        } else if let event = booking.saved {
            HStack(spacing: 8) {
                Text(booking.error ?? "Added \(event.title ?? "") to \(event.calendar?.title ?? "your calendar")")
                    .font(.notch(size: 11, weight: .medium))
                    .foregroundStyle(booking.error == nil ? Color.white.level(0.7) : Theme.red)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Button("Undo") { service.undoBooking() }
                    .buttonStyle(.notch)
                    .font(.notch(size: 11, weight: .semibold))
                    .foregroundStyle(CalendarStyle.eventTime)
            }
            .frame(height: 20)
        }
    }
}

private struct BookingForm: View {
    var service: CalendarService
    @Bindable var booking: CalendarBooking
    @FocusState private var isFocused: Bool
    @Environment(\.pinNotch) private var pinNotch
    @Environment(\.takeKeyboard) private var takeKeyboard

    private static let lengths = [15, 30, 45, 60, 90, 120]

    /// The form leaves the view a moment after the draft is gone.
    private var draft: Binding<CalendarBooking.Draft> {
        Binding(
            get: { booking.draft ?? .init(start: service.selectedDay, minutes: 30) },
            set: { if booking.draft != nil { booking.draft = $0 } }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                TextField("Busy", text: draft.title)
                    .textFieldStyle(.plain)
                    .font(.notch(size: 12))
                    .padding(.horizontal, 8)
                    .frame(height: 24)
                    .background(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous).fill(Theme.selectedFill))
                    .focused($isFocused)
                    .onSubmit { service.saveBooking() }
                DatePicker("Start", selection: draft.start, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .fixedSize()
                Picker("Length", selection: draft.minutes) {
                    ForEach(Set(Self.lengths + [draft.wrappedValue.minutes]).sorted(), id: \.self) { Text("\($0) min").tag($0) }
                }
                .labelsHidden()
                .fixedSize()
                CalendarIconButton(symbol: "checkmark", help: "Add to calendar") { service.saveBooking() }
                    .disabled(service.bookingCalendar == nil)
                CalendarIconButton(symbol: "xmark", help: "Cancel") { booking.draft = nil }
            }
            note
        }
        .controlSize(.small)
        .onKeyPress(.escape) {
            booking.draft = nil
            return .handled
        }
        .onAppear {
            pinNotch()
            takeKeyboard()
            isFocused = true
        }
        // Another day picked in the strip: the same time on that day.
        .onChange(of: service.selectedDay) { _, day in
            let time = Calendar.current.dateComponents([.hour, .minute], from: draft.wrappedValue.start)
            if let start = Calendar.current.date(bySettingHour: time.hour ?? 9, minute: time.minute ?? 0, second: 0, of: day) {
                draft.wrappedValue.start = start
            }
        }
    }

    /// The calendar is always shown and can be changed here; the choice stays the default (spec K-38).
    private var note: some View {
        HStack(spacing: 8) {
            // A menu is as wide as its text; a pop-up picker is as wide as its longest calendar name (spec K-39).
            HStack(spacing: 6) {
                Text("Calendar")
                Menu(service.bookingCalendar.map(BookingCalendarPicker.name) ?? "Choose…") {
                    BookingCalendarPicker(service: service, title: "Calendar")
                        .pickerStyle(.inline)
                        .labelsHidden()
                }
                .accessibilityLabel("Calendar")
                .accessibilityValue(service.bookingCalendar.map(BookingCalendarPicker.name) ?? "Choose…")
            }
            .font(.notch(size: 11))
            if let error = booking.error {
                noteText(error, color: Theme.red)
            } else if let event = CalendarBooking.overlap(draft.wrappedValue.interval, in: service.events) {
                noteText("Overlaps \(event.title)", color: .orange)
            }
        }
    }

    private func noteText(_ text: String, color: Color) -> some View {
        Text(text).font(.notch(size: 10, weight: .medium)).foregroundStyle(color).lineLimit(1)
    }
}

/// The default calendar new blocks go to (spec K-35, K-38).
struct BookingCalendarPicker: View {
    var service: CalendarService
    let title: String

    static func name(_ calendar: EKCalendar) -> String { "\(calendar.title) (\(calendar.source.title))" }

    var body: some View {
        Picker(title, selection: Binding(
            get: { service.bookingCalendar?.calendarIdentifier },
            set: { CalendarBooking.shared.calendarID = $0 }
        )) {
            Text("Choose…").tag(String?.none)
            ForEach(service.writableCalendars, id: \.calendarIdentifier) { calendar in
                Text(Self.name(calendar)).tag(Optional(calendar.calendarIdentifier))
            }
        }
    }
}

struct BookTimeButton: View {
    var service: CalendarService

    var body: some View {
        CalendarIconButton(symbol: "plus", help: "Block time") { service.startBooking() }
    }
}

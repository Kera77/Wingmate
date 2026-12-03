import SwiftUI

/// Day strip on top, the selected day's events below (spec K-4, K-5).
struct CalendarCompactView: View {
    @Bindable var service: CalendarService
    let expand: () -> Void
    @Environment(\.calendarExpandInHeader) private var expandInHeader
    /// The meeting in progress or the next one at the top, set before the first frame: scrolling
    /// there a frame later made the opening jerk (spec K-5b, K-16).
    @State private var topEvent: String?
    /// When the list was last put on the meeting: the panel's growth just after still follows it (spec K-31).
    @State private var focusedAt = Date.distantPast

    init(service: CalendarService, expand: @escaping () -> Void) {
        self.service = service
        self.expand = expand
        _topEvent = State(initialValue: CalendarAgenda.focusEvent(in: service.events(on: service.selectedDay), now: service.now)?.id)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                // The month is written small under the days (spec K-15), not in a column.
                DayStripView(
                    selectedDay: $service.selectedDay,
                    today: service.today,
                    counts: service.dayCounts
                )
                // The strip says where it is: a swipe over it steps the days, wherever the tab
                // picker above has pushed it (spec K-18).
                .id(service.opens)
                .onHover { MonthTilePager.shared.isOverDays = $0 }
                .onDisappear { MonthTilePager.shared.isOverDays = false }
                if service.selectedDay != service.today {
                    // Back to today, only when away from it (spec K-15).
                    Button {
                        withAnimation(Motion.quick) { service.selectedDay = service.today }
                    } label: {
                        Text("Today")
                            .font(.notch(size: 11, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 9)
                            .frame(height: 22)
                            .background(Capsule().fill(Theme.blue))
                    }
                    .buttonStyle(.notch)
                    .notchHover(.capsule)
                    .help("Back to today")
                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
                    .padding(.leading, 6)
                }
                // Beside the Calendar | Weather tabs when there are tabs (spec K-29).
                if !expandInHeader {
                    BookTimeButton(service: service)
                        .padding(.leading, 8)
                    CalendarIconButton(
                        symbol: "arrow.up.left.and.arrow.down.right",
                        help: "Full calendar",
                        action: expand
                    )
                    .padding(.leading, 8)
                }
            }
            .frame(height: NotchGeometry.dayStripHeight)

            VStack(spacing: 0) { dayContent }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder private var dayContent: some View {
        let events = service.events(on: service.selectedDay)
        DayTimelineView(
            events: events, day: service.selectedDay, now: service.now,
            join: { service.join($0) }, book: { service.startBooking($0) }
        )
        .padding(.top, 4)
        BookingBar(service: service)
        if CalendarBooking.shared.draft != nil {
            Spacer(minLength: 0)
        } else if events.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: "calendar.badge.checkmark")
                    .font(.notch(size: 16))
                Text(service.selectedDay == service.today ? "Nothing for today" : "Nothing on this day")
                    .font(.notch(size: 12, weight: .medium))
            }
            .foregroundStyle(Color.white.level(0.55))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    VStack(spacing: 8) {
                        ForEach(events) { event in
                            CompactEventRow(event: event, now: service.now) { service.join(event) }
                                .id(event.id)
                        }
                    }
                    .scrollTargetLayout()
                    .padding(.vertical, 6)
                }
                .initialScroll(to: $topEvent, anchor: .top)
                .scrollIndicators(.never)
                // The panel still grows while it opens: the list is put back on the meeting once laid
                // out and once more when the opening has settled, on every opening (spec K-31).
                .background(GeometryReader { geometry in
                    Color.clear.onChange(of: geometry.size.height) { _, _ in
                        if Date().timeIntervalSince(focusedAt) < 0.6 { focus(proxy) }
                    }
                })
                .onAppear { refocus(proxy) }
                .onChange(of: service.opens) { _, _ in refocus(proxy) }
                .onChange(of: service.selectedDay) { _, _ in focus(proxy) }
                .onChange(of: CalendarAgenda.focusEvent(in: events, now: service.now)?.id) { _, id in
                    withAnimation(Motion.quick) { topEvent = id }
                }
            }
        }
    }
}

extension CalendarCompactView {
    /// Now, after the first layout and when the opening has settled (spec K-31).
    private func refocus(_ proxy: ScrollViewProxy) {
        focus(proxy)
        DispatchQueue.main.async { focus(proxy) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { focus(proxy) }
    }

    /// The meeting in progress or the next one at the top; the first event once all have ended (spec K-5b).
    private func focus(_ proxy: ScrollViewProxy) {
        let events = service.events(on: service.selectedDay)
        guard let id = CalendarAgenda.focusEvent(in: events, now: service.now)?.id ?? events.first?.id else { return }
        focusedAt = Date()
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            topEvent = id
            proxy.scrollTo(id, anchor: .top)
        }
    }
}

/// One event in the module and on the Day tile (spec HT-83).
struct CompactEventRow: View {
    let event: CalendarEvent
    let now: Date
    let join: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(event.title)
                    .font(.notch(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(timeText)
                    .font(.notch(size: 11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(CalendarStyle.eventTime)
            }
            Spacer(minLength: 8)
            if event.meetingURL != nil {
                JoinButton(action: join)
            }
        }
        .opacity(event.hasEnded(at: now) ? 0.45 : 1)
        // Whole-point rows: the ones below and the scroll to them stay on pixels (spec D-40).
        .wholePoints()
    }

    private var timeText: String {
        let weekday = event.start.formatted(.dateTime.weekday(.abbreviated)).capitalized
        if event.isAllDay { return "\(weekday) · all day" }
        return "\(weekday) \(event.start.formatted(date: .omitted, time: .shortened))"
    }
}

private struct CalendarExpandInHeaderKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// The full calendar button sits in the tab row above the calendar (spec K-29).
    var calendarExpandInHeader: Bool {
        get { self[CalendarExpandInHeaderKey.self] }
        set { self[CalendarExpandInHeaderKey.self] = newValue }
    }
}

import SwiftUI

/// The Day tile: the Calendar module on a tile. The module's day strip on top, scrolling, a day
/// picked by a click or a swipe; under it the picked day's events as in the module, at least two
/// in sight, the rest scrolling (spec HT-83).
struct DayTileContent: View {
    @Bindable var calendar: CalendarService

    var body: some View {
        if calendar.access != .granted {
            TileEmptyView(title: "Calendar", text: "Needs access")
        } else {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    DayStripView(selectedDay: $calendar.selectedDay, today: calendar.today, counts: calendar.dayCounts)
                        .id(calendar.opens)
                        .onHover { inside in
                            MonthTilePager.shared.isOverDays = inside
                            if inside { MonthTilePager.shared.daysSpan = DayStripView.reach }
                        }
                    if calendar.selectedDay != calendar.today {
                        Button {
                            withAnimation(Motion.quick) { calendar.selectedDay = calendar.today }
                        } label: {
                            Text("Today")
                                .font(.notch(size: 10, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 7)
                                .frame(height: 20)
                                .background(Capsule().fill(Theme.blue))
                        }
                        .buttonStyle(.plain)
                        .help("Back to today")
                        .transition(.opacity.combined(with: .scale(scale: 0.8)))
                        .padding(.leading, 4)
                    }
                }
                .frame(height: NotchGeometry.dayStripHeight)
                events
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .onDisappear { MonthTilePager.shared.isOverDays = false }
        }
    }

    @ViewBuilder private var events: some View {
        let events = calendar.events(on: calendar.selectedDay)
        if events.isEmpty {
            Text(calendar.selectedDay == calendar.today ? "Nothing for today" : "Nothing on this day")
                .font(.notch(size: 11, weight: .medium))
                .foregroundStyle(Color.white.level(0.55))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    VStack(spacing: 8) {
                        ForEach(events) { event in
                            HStack(spacing: 7) {
                                RoundedRectangle(cornerRadius: 1.5).fill(event.color.color).frame(width: 3, height: 26)
                                CompactEventRow(event: event, now: calendar.now) { calendar.join(event) }
                            }
                            .id(event.id)
                        }
                    }
                    .padding(.vertical, 6)
                    .scrollHandoff()
                }
                .scrollIndicators(.never)
                .scrollBounceBehavior(.basedOnSize)
                // The meeting in progress or the next one at the top, as in the module (spec K-5b).
                .onAppear { focus(events, proxy) }
                .onChange(of: calendar.selectedDay) { _, _ in focus(calendar.events(on: calendar.selectedDay), proxy) }
            }
        }
    }

    private func focus(_ events: [CalendarEvent], _ proxy: ScrollViewProxy) {
        guard let id = CalendarAgenda.focusEvent(in: events, now: calendar.now)?.id else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { proxy.scrollTo(id, anchor: .top) }
    }
}

import SwiftUI

/// The Planner: almost the Calendar module on a tile. A month to pick a day from on the left, in
/// small numbers, and the picked day's meetings on the right, at least three of them in sight
/// (spec HT-73).
struct PlannerTileContent: View {
    @Bindable var calendar: CalendarService
    let size: TileSize

    var body: some View {
        if calendar.access != .granted {
            TileEmptyView(title: "Calendar", text: "Needs access")
        } else {
            HStack(alignment: .top, spacing: 12) {
                PlannerMonth(calendar: calendar, pager: .shared)
                    .frame(width: size.columns > 4 ? 200 : 168)
                Divider().overlay(Color.white.opacity(0.08))
                PlannerDayList(calendar: calendar)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

/// The month as a day picker: small numbers, today red, the picked day ringed, a dot under days
/// with events. A sideways swipe over it pages the months (spec HT-18, HT-73).
private struct PlannerMonth: View {
    @Bindable var calendar: CalendarService
    var pager: MonthTilePager

    var body: some View {
        let month = pager.month()
        let days = HomeMonthGrid.cells(of: month)
        let today = Calendar.current.startOfDay(for: Date())
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text(month, format: HomeMonthGrid.isThisYear(month) ? .dateTime.month(.wide) : .dateTime.month(.abbreviated).year())
                    .font(.notch(size: 11, weight: .semibold))
                    .foregroundStyle(pager.offset == 0 ? Theme.red : .white)
                Spacer(minLength: 0)
                if pager.offset != 0 {
                    Button("Today") {
                        withAnimation(Motion.quick) { pager.reset() }
                        calendar.selectedDay = calendar.today
                    }
                    .buttonStyle(.plain)
                    .font(.notch(size: 9, weight: .medium))
                    .foregroundStyle(Theme.blue)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 1) {
                ForEach(HomeMonthGrid.weekdayLetters(), id: \.self) { letter in
                    Text(letter).font(.notch(size: 8, weight: .medium)).foregroundStyle(.secondary)
                }
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    if let day {
                        dayButton(day, today: today)
                    } else {
                        Text(" ").font(.notch(size: 9))
                    }
                }
            }
        }
        .onHover { pager.isHovered = $0 }
        .onAppear { calendar.ensureLoaded(month: month) }
        .onChange(of: pager.offset) { _, _ in calendar.ensureLoaded(month: pager.month()) }
    }

    private func dayButton(_ day: Date, today: Date) -> some View {
        let isSelected = day == calendar.selectedDay
        let hasEvents = (calendar.dayCounts[day] ?? 0) > 0
        return Button {
            withAnimation(Motion.quick) { calendar.selectedDay = day }
        } label: {
            Text(day, format: .dateTime.day())
                .font(.notch(size: 9.5, weight: day == today || isSelected ? .bold : .regular))
                .monospacedDigit()
                .frame(width: 19, height: 17)
                .background(Circle().fill(day == today ? Theme.red : .clear))
                .overlay(Circle().strokeBorder(isSelected && day != today ? Color.white.opacity(0.8) : .clear, lineWidth: 1))
                .overlay(alignment: .bottom) {
                    if hasEvents { Circle().fill(Color.white.opacity(0.6)).frame(width: 2.5, height: 2.5).offset(y: 2) }
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(day.formatted(date: .complete, time: .omitted))
    }
}

/// The picked day's events: time, the calendar's colour, title, place, Join for online meetings.
/// The list scrolls in the tile and hands over to the Home at its ends (spec HT-55, HT-73).
private struct PlannerDayList: View {
    var calendar: CalendarService

    var body: some View {
        let events = calendar.events(on: calendar.selectedDay)
        VStack(alignment: .leading, spacing: 6) {
            Text(calendar.selectedDay, format: .dateTime.weekday(.wide).month(.wide).day())
                .font(.notch(size: 11, weight: .semibold))
                .foregroundStyle(calendar.selectedDay == calendar.today ? Theme.red : .white)
            if events.isEmpty {
                Text(calendar.selectedDay == calendar.today ? "Nothing for today" : "Nothing on this day")
                    .font(.notch(size: 11))
                    .foregroundStyle(.secondary)
            } else {
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(events) { event in row(event) }
                    }
                    .scrollHandoff()
                }
                .scrollIndicators(.never)
                .scrollBounceBehavior(.basedOnSize)
            }
        }
    }

    private func row(_ event: CalendarEvent) -> some View {
        HStack(alignment: .top, spacing: 7) {
            RoundedRectangle(cornerRadius: 1.5).fill(event.color.color).frame(width: 3, height: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(event.title).font(.notch(size: 11.5, weight: .medium)).lineLimit(1)
                Text(event.isAllDay ? "All day" : event.start.formatted(date: .omitted, time: .shortened)
                     + " – " + event.end.formatted(date: .omitted, time: .shortened))
                    .font(.notch(size: 9.5))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            if event.meetingURL != nil {
                JoinButton { calendar.join(event) }
            }
        }
        .padding(.vertical, 3)
        .padding(.horizontal, 6)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(event.color.color.opacity(0.14)))
    }
}

/// A clock face with hour and minute hands, for the large Clock tile (spec HT-58).
struct AnalogClockFace: View {
    let date: Date

    var body: some View {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        let minutes = Double(parts.minute ?? 0)
        let hours = Double((parts.hour ?? 0) % 12) + minutes / 60
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                Circle().fill(Color.white.opacity(0.06))
                ForEach(0..<12, id: \.self) { mark in
                    Capsule()
                        .fill(Color.white.opacity(mark % 3 == 0 ? 0.8 : 0.35))
                        .frame(width: mark % 3 == 0 ? 2 : 1.2, height: side * 0.07)
                        .sharpOffset(y: -side * 0.42)
                        .rotationEffect(.degrees(Double(mark) * 30))
                }
                hand(length: side * 0.26, width: 3.5, angle: hours * 30)
                hand(length: side * 0.38, width: 2, angle: minutes * 6)
                Circle().fill(Theme.red).frame(width: 6, height: 6)
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityLabel(date.formatted(date: .omitted, time: .shortened))
    }

    private func hand(length: CGFloat, width: CGFloat, angle: Double) -> some View {
        Capsule()
            .fill(Color.white)
            .frame(width: width, height: length)
            .sharpOffset(y: -length / 2)
            .rotationEffect(.degrees(angle))
    }
}

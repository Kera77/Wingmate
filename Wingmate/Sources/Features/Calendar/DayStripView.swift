import SwiftUI

/// Horizontally scrolling row of days; tap a day to select it (spec K-4).
struct DayStripView: View {
    @Binding var selectedDay: Date
    let today: Date
    let counts: [Date: Int]
    /// How many days each side of today: two weeks in the module, two on the Days tile (spec K-15, HT-46).
    var span = DayStripView.reach

    /// Two weeks back and two weeks ahead of today (spec K-15).
    nonisolated static let reach = 14

    /// Today ± the span; around the selected day if the full calendar chose one further away.
    private var days: [Date] {
        Self.days(around: today, selected: selectedDay, span: span)
    }

    /// The day kept within the span (two weeks) of today.
    nonisolated static func clamped(_ day: Date, around today: Date, span: Int = reach, calendar: Calendar = .current) -> Date {
        let distance = calendar.dateComponents([.day], from: today, to: day).day ?? 0
        guard abs(distance) > span else { return day }
        return calendar.date(byAdding: .day, value: distance > 0 ? span : -span, to: today) ?? day
    }

    nonisolated static func days(around today: Date, selected: Date, span: Int = reach, calendar: Calendar = .current) -> [Date] {
        let distance = abs(calendar.dateComponents([.day], from: today, to: selected).day ?? 0)
        let anchor = distance <= span ? today : selected
        return (-span...span).compactMap { calendar.date(byAdding: .day, value: $0, to: anchor) }
    }

    /// The day in the middle of the strip, set before the first frame: scrolling there a frame
    /// later made the opening jerk (spec K-16).
    @State private var centred: Date?

    init(selectedDay: Binding<Date>, today: Date, counts: [Date: Int], span: Int = DayStripView.reach) {
        _selectedDay = selectedDay
        self.today = today
        self.counts = counts
        self.span = span
        _centred = State(initialValue: selectedDay.wrappedValue)
    }

    var body: some View {
        ScrollViewReader { proxy in
            strip
                // The width still grows while the panel opens (and the Today button comes and
                // goes): the selected day is put back in the middle each time (spec K-20).
                .background(GeometryReader { geometry in
                    Color.clear.onChange(of: geometry.size.width) { _, _ in recentre(proxy) }
                })
                .onAppear {
                    DispatchQueue.main.async { recentre(proxy) }
                    // Once more when the opening spring has settled (spec K-23).
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { recentre(proxy) }
                }
        }
    }

    private func recentre(_ proxy: ScrollViewProxy) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { proxy.scrollTo(selectedDay, anchor: .center) }
    }

    private var strip: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                ForEach(days, id: \.self) { day in
                    DayCell(
                        day: day,
                        isToday: day == today,
                        isSelected: day == selectedDay,
                        distance: DayCell.distance(from: selectedDay, to: day),
                        hasEvents: (counts[day] ?? 0) > 0,
                        shownMonth: selectedDay
                    )
                    .id(day)
                    .onTapGesture {
                        withAnimation(Motion.quick) { selectedDay = day }
                    }
                }
            }
            .scrollTargetLayout()
        }
        .initialScroll(to: $centred, anchor: .center)
        // The strip is built around the shown day, so its middle is that day: from the first
        // layout and while the panel grows, before any scrollTo can land (spec K-23).
        .defaultScrollAnchor(.center)
        .scrollIndicators(.never)
        // Five days fit whole: no fading edges there (spec HT-46).
        .mask(span < DayStripView.reach ? LinearGradient(colors: [.black], startPoint: .leading, endPoint: .trailing) : edgeFade)
        // The selected day's month, small in the gap under the days (spec K-15).
        .overlay(alignment: .bottomLeading) {
            Text(selectedDay.formatted(.dateTime.month(.wide)))
                .font(.notch(size: 9, weight: .semibold))
                .foregroundStyle(Color.white.level(0.55))
                // No backing of its own: it would stand as a black patch on glass (spec K-15b).
                .padding(.leading, 6)
                .allowsHitTesting(false)
        }
        .onChange(of: selectedDay) { _, day in
            withAnimation(Motion.quick) { centred = day }
        }
    }

    private var edgeFade: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0),
                .init(color: .black, location: 0.1),
                .init(color: .black, location: 0.92),
                .init(color: .clear, location: 1)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
}

struct DayCell: View {
    let day: Date
    let isToday: Bool
    let isSelected: Bool
    /// Days from the picked day: the size steps down beside it (spec K-22).
    var distance = 0
    let hasEvents: Bool
    /// A day of the month written on the left: its month's start needs no name under it (spec K-30).
    var shownMonth: Date?

    /// Only the picked day is large and bright; today stays blue but dim when another day is
    /// picked, so going back to it shows (spec K-21).
    private var isHighlighted: Bool { isSelected }

    private var isFirstOfMonth: Bool { Calendar.current.component(.day, from: day) == 1 }

    /// Only a month other than the one on the left is named under its first day (spec K-30).
    private var namesMonth: Bool {
        guard isFirstOfMonth else { return false }
        guard let shownMonth else { return true }
        return !Calendar.current.isDate(day, equalTo: shownMonth, toGranularity: .month)
    }

    private var color: Color {
        if isToday { return isSelected ? CalendarStyle.accent : CalendarStyle.accent.opacity(0.6) }
        // A picked weekend day stays red, the dim red brightening like today's blue (spec K-28).
        if Calendar.current.isDateInWeekend(day) { return isSelected ? CalendarStyle.weekend : CalendarStyle.weekend.opacity(0.65) }
        if isSelected { return .white }
        return Color.white.level(0.6)
    }

    var body: some View {
        VStack(spacing: 1) {
            Text(weekdayText)
                .font(.notch(size: 9, weight: isHighlighted ? .bold : .semibold))
                .foregroundStyle(isHighlighted ? color : color.opacity(0.7))
            Text(day.formatted(.dateTime.day()))
                .font(.notch(size: Self.dateSize(distance: isSelected ? 0 : max(distance, 1)), weight: isHighlighted ? .bold : .medium))
                .monospacedDigit()
                .foregroundStyle(color)
                .frame(height: 24)
            Circle()
                .fill(hasEvents ? CalendarStyle.accent : .clear)
                .frame(width: 4, height: 4)
            // Where a new month starts (spec K-15).
            Text(namesMonth ? day.formatted(.dateTime.month(.abbreviated)) : " ")
                .font(.notch(size: 8, weight: .bold))
                .foregroundStyle(Color.white.level(0.55))
                .frame(height: 10)
        }
        .frame(width: Self.width)
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
    }

    static let width: CGFloat = 36

    /// 21 pt for the picked day, 19 beside it, 17 for the rest (spec K-22, K-24).
    static func dateSize(distance: Int) -> CGFloat {
        switch abs(distance) {
        case 0: 21
        case 1: 19
        default: 17
        }
    }

    static func distance(from selected: Date, to day: Date) -> Int {
        abs(Calendar.current.dateComponents([.day], from: selected, to: day).day ?? 0)
    }

    private var weekdayText: String {
        let style: Date.FormatStyle.Symbol.Weekday = isHighlighted ? .abbreviated : .narrow
        return day.formatted(.dateTime.weekday(style)).uppercased()
    }
}

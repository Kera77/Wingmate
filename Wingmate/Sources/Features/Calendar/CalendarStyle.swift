import SwiftUI

/// Shared colors and texts of the calendar views.
enum CalendarStyle {
    static var accent: Color { Theme.blue }
    static let weekend = Color(red: 0.86, green: 0.42, blue: 0.4)
    /// Date and time under a meeting's name (spec K-5).
    static let eventTime = Color(red: 0.3, green: 0.62, blue: 1)
    /// A calm green under white text, not the system's bright green (spec K-26).
    /// The Join capsule's blue, the same on every Join (spec K-27).
    static var joinBlue: Color { Theme.blue }

    /// "Today", "Tomorrow", otherwise the weekday name.
    static func dayTitle(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return "Today" }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)),
           calendar.isDate(date, inSameDayAs: tomorrow) {
            return "Tomorrow"
        }
        return date.formatted(.dateTime.weekday(.wide)).capitalized
    }
}

extension CalendarColor {
    var color: Color {
        Color(red: red, green: green, blue: blue)
    }
}

/// "Join" button; opens the meeting in the default browser. One look everywhere, the Days
/// tile's: a blue capsule with a filled camera and white "Join" (spec K-27). Where "Join" does
/// not fit, only the camera shows (spec PV-77).
struct JoinButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ViewThatFits(in: .horizontal) {
                capsule(Label("Join", systemImage: "video.fill"))
                capsule(Label("Join", systemImage: "video.fill").labelStyle(.iconOnly))
            }
        }
        .buttonStyle(.notch)
        .notchHover(.capsule)
        .help("Join")
        // Join is offered the room before the title beside it truncates.
        .layoutPriority(1)
    }

    private func capsule(_ label: some View) -> some View {
        label
            .font(.notch(size: 10, weight: .semibold))
            .padding(.horizontal, 7)
            .frame(height: 17)
            .foregroundStyle(.white)
            .background(Capsule(style: .continuous).fill(CalendarStyle.joinBlue))
            .contentShape(Capsule())
            .fixedSize()
    }
}

/// Small square icon button (expand/collapse, month navigation).
struct CalendarIconButton: View {
    let symbol: String
    let help: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.notch(size: 10, weight: .semibold))
                .foregroundStyle(Color.white.level(0.8))
                .frame(width: 24, height: 20)
                .background(RoundedRectangle(cornerRadius: AppleStyle.corner(6), style: .continuous).fill(Color.white.level(0.1)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.notch)
        .notchHover(.rounded(AppleStyle.corner(6)))
        .help(help)
    }
}

extension View {
    /// Scrolls to `id` from the first frame on, not a frame later (spec K-16); the anchor needs macOS 15.
    @ViewBuilder
    func initialScroll<ID: Hashable>(to id: Binding<ID?>, anchor: UnitPoint) -> some View {
        if #available(macOS 15, *) {
            scrollPosition(id: id, anchor: anchor)
        } else {
            scrollPosition(id: id)
        }
    }
}

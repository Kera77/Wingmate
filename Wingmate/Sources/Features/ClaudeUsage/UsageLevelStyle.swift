import SwiftUI

/// The usage levels' colours, and a warning that reads on any accent and design (spec CL-17).
enum UsageLevelStyle {
    /// A lighter red than the system's: it stays apart from a red or orange accent in the glass.
    static let critical = Color(red: 1, green: 0.42, blue: 0.4)

    static func color(_ level: UsageLevel, normal: Color = Theme.blue) -> Color {
        switch level {
        case .normal: normal
        case .high: Color.orange
        case .critical: critical
        }
    }
}

extension View {
    /// At 90 % and above the text sits on a dark capsule with a red rim, so the red stands out of
    /// the glass whatever the accent colour (spec CL-17); below it nothing changes.
    func usageWarning(_ level: UsageLevel) -> some View {
        modifier(UsageWarningBacking(isOn: level == .critical))
    }
}

private struct UsageWarningBacking: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        if isOn {
            content
                .foregroundStyle(UsageLevelStyle.critical)
                .padding(.horizontal, 5)
                .background(Capsule().fill(Color.black.opacity(0.72)))
                .overlay(Capsule().strokeBorder(UsageLevelStyle.critical.opacity(0.8), lineWidth: 1))
        } else {
            content
        }
    }
}

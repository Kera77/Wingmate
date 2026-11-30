import AppKit
import SwiftUI

/// The usage levels' colours (spec CL-17, CL-18): the plain system red, except when the glass
/// itself is tinted red or orange; then a much lighter shade of red, which stands out of it.
@MainActor
enum UsageLevelStyle {
    /// A light, pinkish red: still red, but far brighter than a red-tinted glass.
    static let lightRed = Color(red: 1, green: 0.62, blue: 0.6)

    static var critical: Color { glassIsWarm ? lightRed : .red }

    /// Called from views, on the main thread; elsewhere the plain red.
    nonisolated static func color(_ level: UsageLevel, normal: Color) -> Color {
        switch level {
        case .normal: normal
        case .high: Color.orange
        case .critical: Thread.isMainThread ? MainActor.assumeIsolated { critical } : .red
        }
    }

    /// The glass carries a red or orange accent: a glass design with the accent on, and an accent
    /// whose hue is near red (spec CL-18).
    static var glassIsWarm: Bool {
        let defaults = UserDefaults.standard
        let design = defaults.string(forKey: "design").flatMap(NotchDesign.init(rawValue:)) ?? .glass
        let accentOn = defaults.object(forKey: "glassAccent") as? Bool ?? true
        guard design != .black, accentOn else { return false }
        let hex = defaults.string(forKey: AccentColorPicker.key) ?? ""
        return isWarm(AccentColorPicker.color(hex) ?? SystemAccent.shared.color)
    }

    nonisolated static func isWarm(_ color: NSColor) -> Bool {
        guard let rgb = color.usingColorSpace(.sRGB) else { return false }
        return rgb.saturationComponent > 0.3 && (rgb.hueComponent < 0.11 || rgb.hueComponent > 0.92)
    }
}

extension View {
    /// At 90 % and above the text is red, a lighter red on a red or orange glass (spec CL-18).
    /// No capsule, no rim: the percentage looks as it did before CL-17.
    @MainActor
    func usageWarning(_ level: UsageLevel) -> some View {
        modifier(UsageWarningColor(isOn: level == .critical))
    }
}

private struct UsageWarningColor: ViewModifier {
    let isOn: Bool
    private let systemAccent = SystemAccent.shared
    @AppStorage(AccentColorPicker.key) private var accentHex = ""
    @AppStorage("glassAccent") private var glassAccent = true
    @AppStorage("design") private var design = NotchDesign.glass.rawValue

    /// Read from the stored settings, so the colour follows a change of design or accent at once.
    private var color: Color {
        let warm = design != NotchDesign.black.rawValue && glassAccent
            && UsageLevelStyle.isWarm(AccentColorPicker.color(accentHex) ?? systemAccent.color)
        return warm ? UsageLevelStyle.lightRed : .red
    }

    func body(content: Content) -> some View {
        if isOn {
            content.foregroundStyle(color)
        } else {
            content
        }
    }
}

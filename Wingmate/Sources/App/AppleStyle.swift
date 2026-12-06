import AppKit
import SwiftUI

/// The Apple style (spec D-15, D-16): the notch's only look, close to Apple's own design.
enum AppleStyle {
    /// The system's accessibility settings (spec D-15f).
    nonisolated static var reducesMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    nonisolated static var reducesTransparency: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
    }
    nonisolated static var increasesContrast: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
    }

    /// The trial crisp look (spec D-18): deeper glass, lighter fills, stronger text. On by default.
    nonisolated static let crispKey = "crispLook"
    nonisolated static var crisp: Bool { UserDefaults.standard.object(forKey: crispKey) as? Bool ?? true }

    // MARK: - Type (spec D-15a)

    /// The macOS text style sizes: nothing below 9 pt, no 14 pt between body and title 3.
    nonisolated static func textSize(_ size: CGFloat) -> CGFloat {
        switch size {
        case ..<9: return 9
        case 14: return 13
        default: return size
        }
    }

    /// Regular, medium and semibold only; bold and heavier stay for large type.
    nonisolated static func weight(_ weight: Font.Weight, size: CGFloat) -> Font.Weight {
        guard size <= 15, [Font.Weight.bold, .heavy, .black].contains(weight) else { return weight }
        return .semibold
    }

    // MARK: - Levels of white (spec D-15c)

    /// White on the dark notch in four levels, like the system's label colors, instead of a
    /// dozen opacities: primary, secondary, tertiary and the fills below them.
    nonisolated static func level(_ opacity: Double, crisp: Bool = AppleStyle.crisp) -> Double {
        let contrast = increasesContrast
        // Crisp: stronger text, lighter grey fills (spec D-18).
        let crisp = !contrast && crisp
        switch opacity {
        // Nearly invisible fills only catch the mouse: they stay as they are.
        case ..<0.03: return opacity
        case 0.78...: return contrast || crisp ? 1 : 0.86
        case 0.5..<0.78: return contrast ? 0.75 : crisp ? 0.68 : 0.6
        case 0.3..<0.5: return contrast ? 0.55 : 0.4
        case 0.12..<0.3: return contrast ? 0.24 : crisp ? 0.12 : 0.16
        case 0.07..<0.12: return contrast ? 0.16 : crisp ? 0.06 : 0.1
        default: return contrast ? 0.1 : crisp ? 0.035 : 0.05
        }
    }

    // MARK: - Corners (spec D-15d)

    /// Concentric corners: controls 6, rows 8, cards 12, the panel's own larger ones untouched;
    /// a step rounder in the Liquid glass style: 8, 10, 16 (spec LG-8).
    nonisolated static func corner(_ radius: CGFloat, liquid: Bool = NotchDesign.isLiquid) -> CGFloat {
        if liquid, let rounder = liquidCorner(radius) { return rounder }
        switch radius {
        case ..<4: return radius
        case 4..<5.5: return 4
        case 5.5..<7: return 6
        case 7..<10: return 8
        case 10..<15: return 12
        default: return radius
        }
    }

    /// The Liquid glass style's step: controls 8, rows 10, cards 16 (spec LG-8).
    nonisolated static func liquidCorner(_ radius: CGFloat) -> CGFloat? {
        switch radius {
        case 5.5..<7: 8
        case 7..<10: 10
        case 10..<15: 16
        default: nil
        }
    }

    // MARK: - Motion (spec D-15g)

    /// The system's smooth or snappy animation instead of a spring; with *Reduce motion* a short
    /// fade-like ease.
    static func spring(response: Double, dampingFraction: Double) -> Animation {
        if reducesMotion { return .easeInOut(duration: 0.15) }
        return dampingFraction < 0.75 ? .snappy(duration: response) : .smooth(duration: response)
    }
}

extension Font {
    /// `Font.system(size:weight:design:)` that follows the Apple style's type ladder (spec D-15a).
    static func notch(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> Font {
        let size = AppleStyle.textSize(size)
        return .system(size: size, weight: AppleStyle.weight(weight, size: size), design: design)
    }
}

extension Color {
    /// The nearest of the four levels of white to this opacity (spec D-15c).
    func level(_ opacity: Double) -> Color {
        self.opacity(AppleStyle.level(opacity))
    }
}

extension View {
    /// Numbers that change roll over (spec D-15h).
    func numericTransition() -> some View {
        monospacedDigit().contentTransition(.numericText())
    }

    /// A symbol that changes (play and pause, mute) is replaced with the system's effect (spec D-15h).
    func symbolReplace() -> some View {
        contentTransition(.symbolEffect(.replace))
    }
}

// MARK: - Buttons (spec D-15e, D-15i)

/// The plain button of the notch with a hover highlight and a pressed state, like the system's
/// borderless buttons.
struct NotchButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button(configuration).buttonStyle(AppleHoverButtonStyle())
    }
}

extension PrimitiveButtonStyle where Self == NotchButtonStyle {
    static var notch: NotchButtonStyle { NotchButtonStyle() }
}

/// How a notch button answers hover (spec D-15k): a highlight a little larger than the label, a
/// capsule on a small button; or exactly on the button's own background shape (a capsule, a circle,
/// a rounded rectangle) when it has one, so the two never show different outlines; growing a little
/// (the Cleaner, spec TT-30); or nothing, when the label brightens its own background.
enum NotchHover: Equatable {
    case highlight
    case capsule
    case circle
    case rounded(CGFloat)
    case grow
    case custom
}

extension EnvironmentValues {
    @Entry var notchHover: NotchHover = .highlight
}

extension View {
    /// The hover's shape for the notch buttons inside (spec D-15k).
    func notchHover(_ hover: NotchHover) -> some View {
        environment(\.notchHover, hover)
    }
}

private struct AppleHoverButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        HoverBody(configuration: configuration)
    }

    private struct HoverBody: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.notchHover) private var hover
        @Environment(\.notchDesign) private var design
        @State private var isHovered = false

        var body: some View {
            let grows = hover == .grow
            let opacity = configuration.isPressed ? 0.14 : (isHovered ? 0.08 : 0)
            configuration.label
                .background {
                    let fill = Color.white.opacity(opacity)
                    switch hover {
                    case .highlight: HoverHighlight(opacity: opacity)
                    case .capsule: Capsule(style: .continuous).fill(fill)
                    case .circle: Circle().fill(fill)
                    case .rounded(let radius): RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill)
                    case .grow, .custom: EmptyView()
                    }
                }
                .modifier(LiquidHover(hover: hover, isOn: design == .liquid))
                .scaleEffect(grows && isHovered ? 1.08 : 1)
                .opacity(configuration.isPressed ? 0.7 : 1)
                .onHover { isHovered = isEnabled && $0 }
                .animation(Motion.hover, value: isHovered)
        }
    }
}

/// In the Liquid glass style a capsule or round button is glass that answers the pointer itself
/// (spec LG-5); rows and cards stay content, not glass (spec LG-7).
private struct LiquidHover: ViewModifier {
    let hover: NotchHover
    let isOn: Bool

    func body(content: Content) -> some View {
        switch hover {
        case .capsule: content.liquidControl(isOn, in: Capsule(style: .continuous))
        case .circle: content.liquidControl(isOn, in: Circle())
        default: content
        }
    }
}

/// The hover and pressed highlight of a notch button without a background of its own: a capsule
/// up to 32 pt high, a 10 pt curve on a larger row (spec D-15j, D-15k).
struct HoverHighlight: View {
    let opacity: Double

    var body: some View {
        GeometryReader { proxy in
            let outset = Self.outset(height: proxy.size.height)
            let size = CGSize(width: proxy.size.width + 2 * outset, height: proxy.size.height + 2 * outset)
            RoundedRectangle(cornerRadius: Self.radius(for: size), style: .continuous)
                .fill(Color.white.opacity(opacity))
                .frame(width: size.width, height: size.height)
                .offset(x: -outset, y: -outset)
        }
    }

    /// Room around a bare symbol or line of text; a label with a size of its own (an icon's box, a
    /// capsule, a row) is filled exactly, so the hover never reaches out of it (spec D-41).
    nonisolated static func outset(height: CGFloat) -> CGFloat { height >= 20 ? 0 : 3 }

    nonisolated static func radius(for size: CGSize) -> CGFloat {
        let half = min(size.width, size.height) / 2
        return size.height <= 32 ? half : min(half, 10)
    }
}

// MARK: - Root

/// The Apple style's environment for the notch: hierarchical symbols (spec D-15h).
struct AppleStyleRoot: ViewModifier {
    func body(content: Content) -> some View {
        content.symbolRenderingMode(.hierarchical)
    }
}

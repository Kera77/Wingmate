import SwiftUI

/// The Liquid glass style's pieces (spec LG-5…LG-9): glass controls, a container that lets them
/// flow into each other, and the soft scroll edge. Off, below macOS 26 or with *Reduce
/// transparency*, the view stays as it is.
extension View {
    /// The system's interactive glass in `shape`; `selected` lights it a little, like a chosen segment.
    @ViewBuilder func liquidControl<S: Shape>(_ isOn: Bool, in shape: S, selected: Bool = false) -> some View {
        if isOn, !AppleStyle.reducesTransparency {
            if #available(macOS 26.0, *) {
                glassEffect(selected ? .regular.tint(.white.opacity(0.14)).interactive() : .regular.interactive(), in: shape)
            } else {
                self
            }
        } else {
            self
        }
    }

    /// Scrolled content fades softly under the top of the panel (spec LG-7).
    @ViewBuilder func liquidScrollEdge(_ isOn: Bool) -> some View {
        if isOn, #available(macOS 26.0, *) {
            scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            self
        }
    }
}

/// Glass shapes inside merge when close and part like drops (spec LG-6).
struct LiquidContainer<Content: View>: View {
    let isOn: Bool
    var spacing: CGFloat = 8
    @ViewBuilder let content: Content

    var body: some View {
        if isOn, !AppleStyle.reducesTransparency, #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

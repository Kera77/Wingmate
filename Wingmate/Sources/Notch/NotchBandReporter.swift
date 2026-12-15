import SwiftUI

/// Tells the menu bar's colour how far the notch reaches, frame by frame while it grows or shrinks,
/// so the gradient moves in the notch's own animation (spec MB-28).
struct NotchBandReporter: ViewModifier, Animatable {
    /// The drawn notch's middle, right of the display's middle.
    var offset: CGFloat
    var width: CGFloat
    let screen: CGRect

    nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(offset, width) }
        set { (offset, width) = (newValue.first, newValue.second) }
    }

    func body(content: Content) -> some View {
        content.onChange(of: Self.band(offset: offset, width: width, screenWidth: screen.width), initial: true) { _, band in
            MenuBarTintService.shared.setNotchBand(band, screen: screen)
        }
    }

    /// In the menu bar strip's coordinates, inside the display.
    nonisolated static func band(offset: CGFloat, width: CGFloat, screenWidth: CGFloat) -> ClosedRange<CGFloat> {
        let middle = screenWidth / 2 + offset, half = max(width, 0) / 2
        let start = min(max(middle - half, 0), screenWidth)
        return start...max(min(middle + half, screenWidth), start)
    }
}

import SwiftUI

/// The strip's colour, following light and dark mode (spec MB-8).
struct MenuBarTintView: View {
    var service: MenuBarTintService
    /// The notch's place, left clear (spec MB-9).
    var gap: ClosedRange<CGFloat>?
    /// The display it lies on, to follow the notch there (spec MB-28); nil in the preview.
    var screen: CGRect?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { proxy in
            strip(width: proxy.size.width)
        }
        .opacity(service.style.shownOpacity(over: service.liesOver))
        .ignoresSafeArea()
        .mask {
            GeometryReader { proxy in
                Path { path in
                    path.addRect(CGRect(origin: .zero, size: proxy.size))
                    if let gap {
                        path.addRect(CGRect(x: gap.lowerBound, y: 0, width: gap.upperBound - gap.lowerBound, height: proxy.size.height))
                    }
                }
                .fill(style: FillStyle(eoFill: true))
            }
        }
    }

    /// A horizontal gradient runs over the visible strip only, skipping the notch, so its middle colour
    /// lands at the notch's edges rather than behind it (spec MB-21).
    @ViewBuilder
    private func strip(width: CGFloat) -> some View {
        if service.style.isFollowingNotch, width > 0 {
            // The gradient turns at the edges of the notch as wide as it is drawn now (spec MB-28, MB-29), or of a
            // notch-wide band in the middle without one (spec MB-24).
            let band = (service.notchBand(screen: screen) ?? gap).flatMap { $0.upperBound <= width ? $0 : nil }
                ?? ((width - service.notchWidth) / 2)...((width + service.notchWidth) / 2)
            LinearGradient(
                stops: service.style.notchStops(
                    dark: colorScheme == .dark, band: max(band.lowerBound / width, 0)...min(band.upperBound / width, 1)
                ),
                startPoint: .leading, endPoint: .trailing
            )
            .animation(.easeInOut(duration: 0.3), value: colorScheme)
            .animation(.easeInOut(duration: 0.3), value: service.style)
        } else if let gap, !service.style.direction.isVertical, gap.upperBound <= width {
            let visible = width - (gap.upperBound - gap.lowerBound)
            ZStack(alignment: .leading) {
                tint.frame(width: visible).offset(x: gap.upperBound - gap.lowerBound)
                tint.frame(width: visible).frame(width: gap.lowerBound, alignment: .leading).clipped()
            }
            .frame(width: width, alignment: .leading)
            .compositingGroup()
        } else {
            tint
        }
    }

    private var tint: some View {
        let style = service.style
        let vertical = style.direction.isVertical
        return LinearGradient(
            stops: style.stops(dark: colorScheme == .dark),
            startPoint: vertical ? .top : .leading, endPoint: vertical ? .bottom : .trailing
        )
        .animation(.easeInOut(duration: 0.3), value: colorScheme)
        .animation(.easeInOut(duration: 0.3), value: style)
    }
}

/// Under the menu bar's level AppKit would push the strip below the menu bar: it stays on it (spec MB-22).
final class MenuBarTintPanel: NSPanel {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

import SwiftUI

/// Helpers for modules that follow their resized size (spec RS-5).
enum Responsive {
    /// A part of the module's width (e.g. a list beside the content) within sensible bounds.
    nonisolated static func share(_ fraction: CGFloat, of width: CGFloat, in range: ClosedRange<CGFloat>) -> CGFloat {
        min(max((width * fraction).rounded(), range.lowerBound), range.upperBound)
    }

    /// The offset nearest to `x` that puts the edges of a centred, `width`-wide view on whole points (spec D-74).
    nonisolated static func edgeOffset(_ x: CGFloat, width: CGFloat, in container: CGFloat = 0) -> CGFloat {
        let edge = (container - width) / 2
        return (edge + x).rounded() - edge
    }
}

extension View {
    /// Keeps `width` equal to the view's width, without changing its layout.
    func readWidth(_ width: Binding<CGFloat>) -> some View {
        background(GeometryReader { proxy in
            Color.clear
                .onAppear { width.wrappedValue = proxy.size.width }
                .onChange(of: proxy.size.width) { _, new in width.wrappedValue = new }
        })
    }
}

/// Whole points keep text sharp: a layer placed on half a pixel is resampled, blurred on 1×
/// (non-Retina) displays (spec D-40). Computed offsets, positions and sizes go through these.
extension CGFloat {
    nonisolated var whole: CGFloat { rounded() }
}

extension View {
    /// `offset` on whole points (spec D-40).
    func sharpOffset(x: CGFloat = 0, y: CGFloat = 0) -> some View {
        offset(x: x.rounded(), y: y.rounded())
    }

    /// `offset` of a view centred in `container` that puts its edges on whole points: an odd-wide view is centred
    /// on a half one, so a whole offset left both its edges between pixels (spec D-74).
    func edgeOffset(x: CGFloat, width: CGFloat, in container: CGFloat = 0) -> some View {
        offset(x: Responsive.edgeOffset(x, width: width, in: container))
    }

    /// `position` on whole points (spec D-40).
    func sharpPosition(x: CGFloat, y: CGFloat) -> some View {
        position(x: x.rounded(), y: y.rounded())
    }
}

/// Its one child at whole-point size and place: rows whose text makes them 29.6 pt tall put
/// every row below, and a scroll to them, between pixels (spec D-40).
struct WholePointsLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews.first?.sizeThatFits(proposal) ?? .zero
        return CGSize(width: size.width.rounded(.up), height: size.height.rounded(.up))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: bounds.minX.rounded(), y: bounds.minY.rounded()), proposal: ProposedViewSize(bounds.size))
    }
}

extension View {
    /// Whole-point size and place (spec D-40).
    func wholePoints() -> some View {
        WholePointsLayout { self }
    }
}

/// Adaptive grid columns on whole points (spec D-54): as many as fit `minimum`, each a whole
/// number of points wide, so no tile's text lands between pixels. Align the grid to the leading edge.
enum SharpGrid {
    nonisolated static func columns(
        minimum: CGFloat, maximum: CGFloat = .infinity, spacing: CGFloat, in width: CGFloat, alignment: Alignment = .center
    ) -> [GridItem] {
        let count = max(1, Int((width + spacing) / (minimum + spacing)))
        let each = min(((width - spacing * CGFloat(count - 1)) / CGFloat(count)).rounded(.down), maximum)
        return Array(repeating: GridItem(.fixed(max(each, 1)), spacing: spacing, alignment: alignment), count: count)
    }
}

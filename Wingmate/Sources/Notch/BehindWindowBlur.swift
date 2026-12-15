import AppKit
import SwiftUI

/// Blurs what is behind the window: the desktop and other apps (spec D-13b).
struct BehindWindowBlur: NSViewRepresentable {
    /// Rounds the blur in the window server itself: during a Space switch a SwiftUI clip alone let
    /// the material's square corners show through (spec D-70).
    var cornerRadius: CGFloat?

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        view.appearance = NSAppearance(named: .darkAqua)
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        guard context.coordinator.radius != cornerRadius else { return }
        context.coordinator.radius = cornerRadius
        nsView.maskImage = cornerRadius.map(Self.mask)
    }

    final class Coordinator { var radius: CGFloat? }
    func makeCoordinator() -> Coordinator { Coordinator() }

    /// A rounded square whose middle stretches to the view's size, a point inside the pill's edge so
    /// the lighter material never reaches past it (spec D-74).
    static func mask(radius: CGFloat) -> NSImage {
        let side = 2 * radius + 1
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect.insetBy(dx: 1, dy: 1), xRadius: radius - 1, yRadius: radius - 1).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }
}

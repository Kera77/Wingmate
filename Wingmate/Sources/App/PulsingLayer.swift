import AppKit
import SwiftUI

/// Content that pulses on and on (dimming and shrinking a little), run by the window server: the same as a
/// repeating SwiftUI animation redrew the whole notch on every frame, and everything in it, like opening
/// Notes or scrolling, stuttered meanwhile (spec B-21). It takes no clicks of its own.
struct PulsingLayer<Content: View>: NSViewRepresentable {
    /// One way, from bright to dim.
    let duration: TimeInterval
    /// The opacity at its dimmest.
    var dim = 0.62
    /// How much it grows and shrinks around its size.
    var swell = 0.04
    let content: Content

    func makeNSView(context: Context) -> PulsingLayerView {
        PulsingLayerView(content: root(context), duration: duration, dim: dim, swell: swell)
    }

    func updateNSView(_ view: PulsingLayerView, context: Context) {
        view.host.rootView = root(context)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: PulsingLayerView, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions(by: nsView.host.fittingSize)
    }

    private func root(_ context: Context) -> AnyView {
        AnyView(content.frame(maxWidth: .infinity, maxHeight: .infinity).environment(\.self, context.environment))
    }
}

final class PulsingLayerView: NSView {
    static let key = "pulse"

    let host: NSHostingView<AnyView>
    private let duration: TimeInterval
    private let dim: Double
    private let swell: Double
    private var pulsedSize = CGSize.zero

    init(content: AnyView, duration: TimeInterval, dim: Double, swell: Double) {
        host = NSHostingView(rootView: content)
        self.duration = duration
        self.dim = dim
        self.swell = swell
        super.init(frame: .zero)
        wantsLayer = true
        host.wantsLayer = true
        addSubview(host)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not from a nib") }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// Out of a window the layer loses its animation.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        pulsedSize = .zero
        needsLayout = true
    }

    override func layout() {
        super.layout()
        host.frame = bounds
        guard window != nil, bounds.size != pulsedSize, !bounds.isEmpty, let layer = host.layer else { return }
        pulsedSize = bounds.size
        let opacity = CABasicAnimation(keyPath: "opacity")
        opacity.fromValue = 1
        opacity.toValue = dim
        let transform = CABasicAnimation(keyPath: "transform")
        transform.fromValue = scaled(1 + swell, around: layer)
        transform.toValue = scaled(1 - swell, around: layer)
        let pulse = CAAnimationGroup()
        pulse.animations = [opacity, transform]
        pulse.duration = duration
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        pulse.isRemovedOnCompletion = false
        layer.add(pulse, forKey: Self.key)
    }

    /// Around the middle, wherever AppKit puts the layer's anchor.
    private func scaled(_ scale: CGFloat, around layer: CALayer) -> CATransform3D {
        let toMiddle = CGSize(
            width: (0.5 - layer.anchorPoint.x) * bounds.width, height: (0.5 - layer.anchorPoint.y) * bounds.height
        )
        let moved = CATransform3DMakeTranslation(toMiddle.width * (1 - scale), toMiddle.height * (1 - scale), 0)
        return CATransform3DScale(moved, scale, scale, 1)
    }
}

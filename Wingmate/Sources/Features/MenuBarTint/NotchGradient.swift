import AppKit
import SwiftUI

/// The gradient that follows the notch, drawn by a layer: while the notch moves only the layer's
/// stops change. As a SwiftUI gradient the whole strip was laid out and drawn again on every frame
/// of the opening, which made it stutter (spec MB-30).
struct NotchGradient: NSViewRepresentable {
    let service: MenuBarTintService
    let style: MenuBarTintStyle
    let isDark: Bool
    /// The physical notch's place, until the drawn one is known.
    let gap: ClosedRange<CGFloat>?
    /// The display it lies on; nil in the preview.
    let screen: CGRect?
    /// Where no notch is known: a band this wide in the middle (spec MB-24).
    let notchWidth: CGFloat

    func makeNSView(context: Context) -> NotchGradientView {
        let view = NotchGradientView()
        service.gradients.add(view)
        return view
    }

    func updateNSView(_ view: NotchGradientView, context: Context) {
        view.show(self)
    }
}

final class NotchGradientView: NSView {
    private let gradient = CAGradientLayer()
    private var config: NotchGradient?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        gradient.startPoint = CGPoint(x: 0, y: 0.5)
        gradient.endPoint = CGPoint(x: 1, y: 0.5)
        layer?.addSublayer(gradient)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { nil }

    /// A changed colour fades over, as the other tints do (spec MB-8).
    func show(_ config: NotchGradient) {
        let isFirst = self.config == nil
        self.config = config
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.3)
        CATransaction.setDisableActions(isFirst)
        gradient.colors = config.style.notchColors(dark: config.isDark).map(TintColor.cgColor)
        place()
        CATransaction.commit()
    }

    override func layout() {
        super.layout()
        follow()
    }

    func follow(screen: CGRect) {
        if config?.screen == screen { follow() }
    }

    /// The notch is drawn elsewhere or in another size now: at once, its animation calls every frame (spec MB-28).
    private func follow() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradient.frame = bounds
        place()
        CATransaction.commit()
    }

    private func place() {
        let width = bounds.width
        guard let config, width > 0 else { return }
        let band = (config.service.notchBand(screen: config.screen) ?? config.gap).flatMap { $0.upperBound <= width ? $0 : nil }
            ?? ((width - config.notchWidth) / 2)...((width + config.notchWidth) / 2)
        let part = Double(max(band.lowerBound / width, 0))...Double(min(band.upperBound / width, 1))
        let fade = Double(MenuBarTintStyle.notchFade / width)
        gradient.locations = config.style.notchLocations(band: part, fade: fade).map { NSNumber(value: $0) }
    }
}

extension MenuBarTintStyle {
    /// How far the colour has gone towards the outer ones at the notch's edges: past halfway, so little of
    /// the middle colour reaches out beside the notch (spec MB-31).
    static let edgeShare = 0.65

    /// Following the notch: the middle colour in the middle of the notch, mostly gone at its edges, the
    /// outer ones after them (spec MB-29, MB-31), in the order of `notchLocations`.
    func notchColors(dark isDark: Bool) -> [String] {
        let hexes = colors(dark: isDark)
        guard hexes.count == 3 else { return Array(repeating: hexes[0], count: 7) }
        return [
            hexes[0], hexes[0], TintColor.mixed(hexes[1], hexes[0], share: Self.edgeShare), hexes[1],
            TintColor.mixed(hexes[1], hexes[2], share: Self.edgeShare), hexes[2], hexes[2]
        ]
    }

    /// How far from the notch's edges the outer colours are full, in points: the same whatever the
    /// notch's width, so the glow moves with it unchanged (spec MB-32).
    static let notchFade: CGFloat = 300

    /// Where those stand for the notch's `band`; `fade`: `notchFade`; both as parts (0…1) of the strip.
    func notchLocations(band: ClosedRange<Double>, fade: Double) -> [Double] {
        [
            0, max(band.lowerBound - fade, 0), band.lowerBound, (band.lowerBound + band.upperBound) / 2,
            band.upperBound, min(band.upperBound + fade, 1), 1
        ]
    }
}

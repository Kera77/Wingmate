import AppKit
import SwiftUI

/// Four bars in the cover's place with the monochrome player (spec MU-24): they move while music plays
/// and stand low when paused. Run by the window server, so the notch is not redrawn for them (spec B-21).
struct MusicBars: NSViewRepresentable {
    let isPlaying: Bool

    func makeNSView(context: Context) -> MusicBarsView { MusicBarsView() }

    func updateNSView(_ view: MusicBarsView, context: Context) {
        view.moves = isPlaying && !AppleStyle.reducesMotion
    }
}

final class MusicBarsView: NSView {
    var moves = false {
        didSet { if moves != oldValue { arrange() } }
    }

    /// Each bar's way from low to high takes its own time, so they never move as one.
    private static let tempos: [TimeInterval] = [0.42, 0.31, 0.5, 0.36]
    private static let resting: CGFloat = 0.3
    private let bars = tempos.map { _ in CALayer() }

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        for bar in bars {
            bar.backgroundColor = NSColor.white.cgColor
            layer?.addSublayer(bar)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not from a nib") }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// Out of a window the layers lose their animations.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        arrange()
    }

    override func layout() {
        super.layout()
        arrange()
    }

    private func arrange() {
        guard window != nil, !bounds.isEmpty else { return }
        let side = min(bounds.width, bounds.height)
        // Whole points keep the bars sharp on 1x displays (spec D-40).
        let width = max((side * 0.1).rounded(), 2)
        let height = max((side * 0.6).rounded(), 6)
        let step = width * 2
        let start = ((bounds.width - step * CGFloat(bars.count) + width) / 2).rounded()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (index, bar) in bars.enumerated() {
            bar.frame = CGRect(x: start + CGFloat(index) * step, y: ((bounds.height - height) / 2).rounded(), width: width, height: height)
            bar.cornerRadius = width / 2
            bar.removeAllAnimations()
            guard moves else {
                // The height itself, not a squeezed bar: its ends stay round.
                let low = max((height * Self.resting).rounded(), width)
                bar.frame = CGRect(x: bar.frame.minX, y: ((bounds.height - low) / 2).rounded(), width: width, height: low)
                continue
            }
            let move = CABasicAnimation(keyPath: "bounds.size.height")
            move.fromValue = max(height * Self.resting, width)
            move.toValue = height
            move.duration = Self.tempos[index]
            move.autoreverses = true
            move.repeatCount = .infinity
            move.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            move.isRemovedOnCompletion = false
            bar.add(move, forKey: "bars")
        }
        CATransaction.commit()
    }
}

extension MusicService {
    /// The ring's, the position's and the artist's colour: the cover's, or the glass's tint with the
    /// monochrome player (spec MU-3, MU-25).
    var shownTint: Color {
        guard MusicPlayerSettings.shared.isMonochrome else { return tint.color }
        let dark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let menuBar = usesGlass ? MenuBarTintService.shared.style.glassColor(dark: dark) : nil
        let hex = UserDefaults.standard.string(forKey: AccentColorPicker.key) ?? ""
        let color = menuBar ?? AccentColorPicker.color(hex) ?? SystemAccent.shared.color
        guard let rgb = color.usingColorSpace(.sRGB) else { return tint.color }
        return ArtworkColor.brightened(
            ArtworkColor.RGB(red: rgb.redComponent, green: rgb.greenComponent, blue: rgb.blueComponent)
        ).color
    }
}

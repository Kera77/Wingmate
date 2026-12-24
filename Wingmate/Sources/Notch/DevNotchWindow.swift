import AppKit
import SwiftUI

/// The Dev build's stand-in display (spec U-15): a movable, resizable window drawn like the top of a
/// notched screen, whose content the one notch panel takes as its screen.
@MainActor
final class DevNotchWindow: NSWindow {
    static let shared = DevNotchWindow()

    /// A MacBook-like notch and menu bar, as tall as this Mac's own notch if it has one (spec N-62).
    private static let macNotchSize = CGSize(
        width: 185, height: NSScreen.screens.map(\.safeAreaInsets.top).max().flatMap { $0 > 0 ? $0 : nil } ?? 32
    )

    /// Stands in for an external display without a notch, e.g. to try the pill (spec U-23).
    private(set) var isExternal = UserDefaults.standard.bool(forKey: "WingmateDevExternal")

    /// Stands in for a MacBook without a notch and its thin menu bar (spec U-36).
    private(set) var isNotchlessMac = UserDefaults.standard.bool(forKey: "WingmateDevNotchlessMac")

    private var hasNotch: Bool { !isExternal && !isNotchlessMac }
    private var notchSize: CGSize {
        CGSize(width: Self.macNotchSize.width, height: isNotchlessMac ? NotchGeometry.minimumVirtualNotchHeight : Self.macNotchSize.height)
    }

    /// Called once the window was moved or resized, so the notch is built again.
    var onChange: () -> Void = {}
    /// Called when the window takes the keys, so a notch that wants them gets them (spec U-17).
    var onBecameKey: () -> Void = {}

    override func becomeKey() {
        super.becomeKey()
        DispatchQueue.main.async { [weak self] in self?.onBecameKey() }
    }

    private init() {
        let visible = NSScreen.main?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        let size = CGSize(width: min(1512, visible.width - 40), height: min(640, visible.height - 40))
        super.init(
            contentRect: CGRect(origin: CGPoint(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2), size: size),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        title = "Wingmate Dev"
        isReleasedWhenClosed = false
        contentMinSize = CGSize(width: 900, height: 400)
        contentView = Backdrop(notchSize: notchSize, hasNotch: hasNotch)
        showTint()
        setFrameAutosaveName("WingmateDevNotchWindow")
        for name in [NSWindow.didMoveNotification, NSWindow.didEndLiveResizeNotification] {
            NotificationCenter.default.addObserver(forName: name, object: self, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.showTint()
                    self?.onChange()
                }
            }
        }
        orderFrontRegardless()
    }

    /// The Display menu's switch between a notched and an external display (spec U-23).
    @objc func toggleExternal(_ sender: NSMenuItem) {
        setDisplay(external: !isExternal, notchlessMac: false)
    }

    /// The Display menu's MacBook without a notch (spec U-36).
    @objc func toggleNotchlessMac(_ sender: NSMenuItem) {
        setDisplay(external: false, notchlessMac: !isNotchlessMac)
    }

    /// One stand-in at a time; the menu's ticks follow in `validateMenuItem`.
    private func setDisplay(external: Bool, notchlessMac: Bool) {
        (isExternal, isNotchlessMac) = (external, notchlessMac)
        UserDefaults.standard.set(external, forKey: "WingmateDevExternal")
        UserDefaults.standard.set(notchlessMac, forKey: "WingmateDevNotchlessMac")
        contentView = Backdrop(notchSize: notchSize, hasNotch: hasNotch)
        showTint()
        onChange()
    }

    override func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(toggleExternal(_:)): item.state = isExternal ? .on : .off
        case #selector(toggleNotchlessMac(_:)): item.state = isNotchlessMac ? .on : .off
        default: return super.validateMenuItem(item)
        }
        return true
    }

    /// The menu bar's colour in the window's own strip, to try it here too (spec U-34).
    private func showTint() {
        guard let content = contentView else { return }
        let screen = geometry.screenFrame, size = notchSize
        let start = ((screen.width - size.width) / 2).rounded(.down)
        let strip = NSHostingView(rootView: DevTintStrip(gap: !hasNotch ? nil : start...(start + size.width), screen: screen))
        strip.frame = CGRect(x: 0, y: content.bounds.maxY - size.height, width: content.bounds.width, height: size.height)
        strip.autoresizingMask = [.width, .minYMargin]
        content.subviews.forEach { $0.removeFromSuperview() }
        content.addSubview(strip)
    }

    private struct DevTintStrip: View {
        let gap: ClosedRange<CGFloat>?
        let screen: CGRect

        var body: some View {
            if MenuBarTintService.shared.style.kind != .off {
                MenuBarTintView(service: .shared, gap: gap, screen: screen)
            }
        }
    }

    /// Its close button quits the Dev build (spec U-16).
    override func close() {
        super.close()
        NSApp.terminate(nil)
    }

    /// The content area as a notched display.
    var geometry: NotchGeometry {
        let screen = contentRect(forFrameRect: frame)
        let side = ((screen.width - notchSize.width) / 2).rounded(.down)
        return NotchGeometry.make(
            screenFrame: screen,
            safeAreaTop: hasNotch ? notchSize.height : 0,
            auxiliaryLeftWidth: side,
            auxiliaryRightWidth: side,
            menuBarHeight: notchSize.height,
            isNotchlessMac: isNotchlessMac
        )
    }

    /// A dark desktop with a menu bar strip and, unless external, the black notch in its middle.
    private final class Backdrop: NSView {
        let notchSize: CGSize
        let hasNotch: Bool

        init(notchSize: CGSize, hasNotch: Bool) {
            self.notchSize = notchSize
            self.hasNotch = hasNotch
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        override func draw(_ dirtyRect: NSRect) {
            NSColor(white: 0.22, alpha: 1).setFill()
            bounds.fill()
            NSColor(white: 0.12, alpha: 1).setFill()
            CGRect(x: 0, y: bounds.maxY - notchSize.height, width: bounds.width, height: notchSize.height).fill()
            guard hasNotch else { return }
            NSColor.black.setFill()
            let notch = CGRect(
                x: ((bounds.width - notchSize.width) / 2).rounded(.down), y: bounds.maxY - notchSize.height,
                width: notchSize.width, height: notchSize.height
            )
            NSBezierPath(roundedRect: notch, xRadius: 8, yRadius: 8).fill()
            CGRect(x: notch.minX, y: notch.midY, width: notch.width, height: notch.height / 2).fill()
        }
    }
}

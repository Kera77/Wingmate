import AppKit

/// The Dev build's stand-in display (spec U-15): a movable, resizable window drawn like the top of a
/// notched screen, whose content the one notch panel takes as its screen.
@MainActor
final class DevNotchWindow: NSWindow {
    static let shared = DevNotchWindow()

    /// A MacBook-like notch and menu bar.
    private static let notchSize = CGSize(width: 185, height: 32)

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
        contentView = Backdrop(notchSize: Self.notchSize)
        setFrameAutosaveName("WingmateDevNotchWindow")
        for name in [NSWindow.didMoveNotification, NSWindow.didEndLiveResizeNotification] {
            NotificationCenter.default.addObserver(forName: name, object: self, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.onChange() }
            }
        }
        orderFrontRegardless()
    }

    /// Its close button quits the Dev build (spec U-16).
    override func close() {
        super.close()
        NSApp.terminate(nil)
    }

    /// The content area as a notched display.
    var geometry: NotchGeometry {
        let screen = contentRect(forFrameRect: frame)
        let side = ((screen.width - Self.notchSize.width) / 2).rounded(.down)
        return NotchGeometry.make(
            screenFrame: screen,
            safeAreaTop: Self.notchSize.height,
            auxiliaryLeftWidth: side,
            auxiliaryRightWidth: side,
            menuBarHeight: Self.notchSize.height
        )
    }

    /// A dark desktop with a menu bar strip and the black notch in its middle.
    private final class Backdrop: NSView {
        let notchSize: CGSize

        init(notchSize: CGSize) {
            self.notchSize = notchSize
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        override func draw(_ dirtyRect: NSRect) {
            NSColor(white: 0.22, alpha: 1).setFill()
            bounds.fill()
            NSColor(white: 0.12, alpha: 1).setFill()
            CGRect(x: 0, y: bounds.maxY - notchSize.height, width: bounds.width, height: notchSize.height).fill()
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

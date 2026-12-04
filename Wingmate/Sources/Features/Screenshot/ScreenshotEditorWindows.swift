import AppKit
import SwiftUI

/// The screenshot editor in windows of its own (spec SH-22…SH-25): movable, resizable, onto any
/// display, one window per shot; the place and size are kept for the next one.
@MainActor
final class ScreenshotEditorWindows: NSObject, NSWindowDelegate {
    static let shared = ScreenshotEditorWindows()
    static let frameKey = "screenshotEditorFrame"

    private var windows: [NSWindow: ScreenshotEditor] = [:]
    /// The app that had the keyboard before the first window; it gets it back after the last (spec SH-24).
    private var appBefore: NSRunningApplication?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var openCount: Int { windows.count }

    func open(_ editor: ScreenshotEditor, settings: ScreenshotSettings) {
        if windows.isEmpty, let front = NSWorkspace.shared.frontmostApplication, front.processIdentifier != getpid() {
            appBefore = front
        }
        // A plain dark macOS window: the system draws its smooth rounded corners and shadow; the
        // toolbar is its title bar, without the traffic lights (spec SH-28).
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 620),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false
        )
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.title = editor.url.deletingPathExtension().lastPathComponent
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            window.standardWindowButton(button)?.isHidden = true
        }
        window.isReleasedWhenClosed = false
        window.isOpaque = true
        window.backgroundColor = Self.background
        window.minSize = NSSize(width: 640, height: 360)
        window.appearance = NSAppearance(named: .darkAqua)
        window.tabbingMode = .disallowed
        window.delegate = self
        let hosting = NSHostingView(rootView: content(editor, settings: settings, window: window))
        // No title bar inset: the toolbar starts at the window's top edge (spec SH-32).
        hosting.safeAreaRegions = []
        window.contentView = hosting
        window.setFrame(frame(for: window), display: false)
        windows[window] = editor
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        DiagnosticsLog.append("screenshots", "editor window opened (\(windows.count) open)")
    }

    /// The window's dark grey, like the system's own screenshot window.
    static let background = NSColor(white: 0.12, alpha: 1)

    /// Always the black design: in a window there is no glass (spec SH-28).
    private func content(_ editor: ScreenshotEditor, settings: ScreenshotSettings, window: NSWindow) -> some View {
        ScreenshotEditorView(editor: editor, settings: settings, notchHeight: 0, isWindow: true) { [weak window] in
            window?.performClose(nil)
        } done: { [weak self, weak window] in
            guard let window else { return }
            self?.closeWithoutAsking(window)
        }
        // Up to the window's top edge: the title bar's safe area left an empty grey band above
        // the toolbar (spec SH-32).
        .ignoresSafeArea()
        .background(Color(nsColor: Self.background))
        .environment(\.notchDesign, .black)
        .environment(\.colorScheme, .dark)
    }

    // MARK: - Place (spec SH-23)

    /// The last place and size if its display is still there, else the middle of the display
    /// under the pointer; each further window a little lower and to the right.
    private func frame(for window: NSWindow) -> NSRect {
        let offset = CGFloat(windows.count) * 26
        if let saved = defaults.string(forKey: Self.frameKey).map(NSRectFromString), saved.width > 100,
           NSScreen.screens.contains(where: { $0.visibleFrame.intersects(saved) }) {
            return saved.offsetBy(dx: offset, dy: -offset)
        }
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main ?? NSScreen.screens.first
        guard let visible = screen?.visibleFrame else { return window.frame }
        let size = NSSize(width: min(visible.width * 0.7, 1400), height: min(visible.height * 0.75, 950))
        return NSRect(
            x: visible.midX - size.width / 2 + offset, y: visible.midY - size.height / 2 - offset,
            width: size.width, height: size.height
        ).integral
    }

    private func remember(_ window: NSWindow) {
        defaults.set(NSStringFromRect(window.frame), forKey: Self.frameKey)
    }

    func windowDidMove(_ notification: Notification) {
        if let window = notification.object as? NSWindow { remember(window) }
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        if let window = notification.object as? NSWindow { remember(window) }
    }

    // MARK: - Closing (spec SH-24)

    /// Unsaved changes: Save, Discard or Cancel.
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard let editor = windows[sender] else { return true }
        editor.commitText()
        guard editor.hasChanges else { return true }
        let alert = NSAlert()
        alert.messageText = "Save the changes to this screenshot?"
        alert.informativeText = "Discarded changes are lost."
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Discard")
        alert.addButton(withTitle: "Cancel")
        alert.beginSheetModal(for: sender) { [weak self] response in
            MainActor.assumeIsolated {
                switch response {
                case .alertFirstButtonReturn:
                    if editor.save() { self?.closeWithoutAsking(sender) }
                case .alertSecondButtonReturn:
                    self?.closeWithoutAsking(sender)
                default:
                    break
                }
            }
        }
        return false
    }

    private func closeWithoutAsking(_ window: NSWindow) {
        windows[window] = nil
        window.delegate = nil
        window.close()
        finished(window)
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, windows[window] != nil else { return }
        windows[window] = nil
        finished(window)
    }

    /// After the last window the app from before gets the keyboard back (spec SH-7b).
    private func finished(_ window: NSWindow) {
        remember(window)
        ColorPanelBridge.shared.editorClosed()
        guard windows.isEmpty else { return }
        let before = appBefore
        appBefore = nil
        if let before, !before.isTerminated {
            before.activate()
        } else {
            NSApp.deactivate()
        }
    }
}

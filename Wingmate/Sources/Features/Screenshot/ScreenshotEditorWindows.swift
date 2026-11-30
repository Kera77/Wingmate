import AppKit
import SwiftUI

/// The screenshot editor in windows of its own (spec SH-22…SH-25): movable, resizable, onto any
/// display, one window per shot; the place and size are kept for the next one.
@MainActor
final class ScreenshotEditorWindows: NSObject, NSWindowDelegate {
    static let shared = ScreenshotEditorWindows()
    static let frameKey = "screenshotEditorFrame"
    /// Room for the window's traffic lights above the toolbar.
    private static let titleBarHeight: CGFloat = 34

    private var windows: [NSWindow: ScreenshotEditor] = [:]
    /// The app that had the keyboard before the first window; it gets it back after the last (spec SH-24).
    private var appBefore: NSRunningApplication?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var openCount: Int { windows.count }

    func open(_ editor: ScreenshotEditor, settings: ScreenshotSettings, design: NotchDesign) {
        if windows.isEmpty, let front = NSWorkspace.shared.frontmostApplication, front.processIdentifier != getpid() {
            appBefore = front
        }
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 620),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false
        )
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.title = editor.url.deletingPathExtension().lastPathComponent
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.minSize = NSSize(width: 640, height: 360)
        window.appearance = NSAppearance(named: .darkAqua)
        window.delegate = self
        window.contentView = NSHostingView(rootView: content(editor, settings: settings, design: design, window: window))
        window.setFrame(frame(for: window), display: false)
        windows[window] = editor
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        DiagnosticsLog.append("screenshots", "editor window opened (\(windows.count) open)")
    }

    private func content(_ editor: ScreenshotEditor, settings: ScreenshotSettings, design: NotchDesign, window: NSWindow) -> some View {
        ScreenshotEditorView(editor: editor, settings: settings, notchHeight: Self.titleBarHeight) { [weak window] in
            window?.performClose(nil)
        } done: { [weak self, weak window] in
            guard let window else { return }
            self?.closeWithoutAsking(window)
        }
        .background(DesignBackground(design: design, shape: Rectangle(), topRow: Self.titleBarHeight))
        .environment(\.notchDesign, design)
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

import AppKit
import SwiftTerm

/// SwiftTerm's terminal in the notch's look: SF Mono on black, Option as Meta (spec TE-1, TE-2).
final class NotchTerminalView: LocalProcessTerminalView {
    static let scrollback = 10_000
    /// Clicked: this panel of a split tab is the one in use (spec TE-18).
    var onFocus: (() -> Void)?

    /// ⌘F: the terminal's own find bar (spec TE-15).
    func showFind() {
        let item = NSMenuItem()
        item.tag = Int(NSFindPanelAction.showFindPanel.rawValue)
        performFindPanelAction(item)
    }

    /// ⌘K: the lines scrolled away go, as in Terminal.
    func clearScrollback() {
        let terminal = getTerminal()
        terminal.changeHistorySize(0)
        terminal.changeHistorySize(Self.scrollback)
    }

    func configure(fontSize: CGFloat) {
        font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        nativeBackgroundColor = .black
        nativeForegroundColor = NSColor(white: 0.92, alpha: 1)
        optionAsMetaKey = true
    }

    /// Nothing below to scroll to, and no program takes the scrolling: a swipe up is free (spec TE-11).
    var isAtEnd: Bool {
        let terminal = getTerminal()
        guard !terminal.isCurrentBufferAlternate, terminal.mouseMode == .off else { return false }
        return !canScroll || scrollPosition >= 1
    }
}

/// Holds one shown terminal in the panel, takes the module's ⌘ keys and pastes the paths
/// of files dropped on it (spec TE-2, TE-4, TE-7). One terminal view moves between the panels
/// of the displays, so the shell is the same everywhere.
final class TerminalContainerView: NSView {
    weak var store: TerminalStore?
    private(set) weak var terminal: NotchTerminalView?
    /// The module is the one shown: it types at once, without a click (spec TE-10).
    private var isActive = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        clipsToBounds = true
        // Black at once over the whole new size while the terminal reflows at the end (spec TE-19).
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        registerForDraggedTypes([.fileURL])
        // A click on either panel of a split tab makes it the one that types (spec TE-18).
        let click = NSClickGestureRecognizer(target: self, action: #selector(clicked))
        click.delaysPrimaryMouseButtonEvents = false
        addGestureRecognizer(click)
    }

    @objc private func clicked() {
        terminal?.onFocus?()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func setActive(_ active: Bool) {
        guard active != isActive else { return }
        isActive = active
        guard active else { return }
        // The panel may take the keyboard only a moment after it opens.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isActive, let panel = self.window as? NotchPanel, panel.allowsKey else { return }
            if !panel.isKeyWindow { panel.makeKey() }
            self.takeFocus()
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self, name: NSWindow.didBecomeKeyNotification, object: nil)
        guard let window else { return }
        // Handing the keyboard back clears what types in the panel: the terminal types again
        // whenever the panel gets the keys.
        NotificationCenter.default.addObserver(
            self, selector: #selector(windowBecameKey), name: NSWindow.didBecomeKeyNotification, object: window
        )
        if isActive { takeFocus() }
    }

    @objc private func windowBecameKey() {
        // Not from a text field, e.g. in the settings.
        guard isActive, !(window?.firstResponder is NSText) else { return }
        takeFocus()
    }

    func show(_ view: NotchTerminalView) {
        if view.superview !== self {
            subviews.forEach { $0.removeFromSuperview() }
            view.frame = bounds
            addSubview(view)
        }
        terminal = view
    }

    func takeFocus() {
        guard let terminal, let window, window.firstResponder !== terminal else { return }
        window.makeFirstResponder(terminal)
    }

    /// The terminal's size follows once the panel has settled (spec TE-19).
    private var resizeWork: DispatchWorkItem?

    /// While the panel grows or shrinks (⌘D, resizing) the terminal keeps its size, clipped, and
    /// reflows once at the end, not on every frame of the animation (spec TE-19).
    override func layout() {
        super.layout()
        guard let terminal, terminal.frame != bounds else { return }
        resizeWork?.cancel()
        guard !terminal.frame.isEmpty else {
            terminal.frame = bounds
            return
        }
        let work = DispatchWorkItem { [weak self] in
            guard let self, let terminal = self.terminal else { return }
            terminal.frame = self.bounds
        }
        resizeWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
    }

    // MARK: - ⌘ keys (spec TE-2, TE-4)

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard let terminal, let store, window?.firstResponder === terminal,
              event.modifierFlags.contains(.command) else { return super.performKeyEquivalent(with: event) }
        let key = event.charactersIgnoringModifiers ?? ""
        if edits(key, in: terminal) || tabs(key, shift: event.modifierFlags.contains(.shift), in: store) { return true }
        return super.performKeyEquivalent(with: event)
    }

    /// ⌘C ⌘V ⌘A ⌘K, as in Terminal.
    private func edits(_ key: String, in terminal: NotchTerminalView) -> Bool {
        switch key {
        case "c": terminal.copy(self)
        case "v": terminal.paste(self)
        case "a": terminal.selectAll(nil)
        case "f": terminal.showFind()
        case "k":
            terminal.clearScrollback()
            terminal.send(txt: "\u{0C}")
        default: return false
        }
        return true
    }

    /// Tabs and the font size.
    private func tabs(_ key: String, shift: Bool, in store: TerminalStore) -> Bool {
        switch key {
        case "t": store.newSession()
        case "w": store.closeFocused()
        case "d": store.toggleSplit()
        case "=", "+": store.setFontSize(store.fontSize + 1)
        case "-": store.setFontSize(store.fontSize - 1)
        case "0": store.setFontSize(nil)
        case "{", "[" where shift: store.step(by: -1)
        case "}", "]" where shift: store.step(by: 1)
        default:
            guard let digit = Int(key), (1...9).contains(digit) else { return false }
            store.select(index: digit - 1)
        }
        return true
    }

    // MARK: - Dropped files (spec TE-7)

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        terminal == nil ? [] : .copy
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]
        guard let terminal, let urls, !urls.isEmpty else { return false }
        terminal.send(txt: TerminalPaths.quoted(urls.map(\.path)) + " ")
        window?.makeKeyAndOrderFront(nil)
        takeFocus()
        return true
    }
}

enum TerminalPaths {
    /// Paths as the shell reads them: each in single quotes, separated by spaces (spec TE-7).
    static func quoted(_ paths: [String]) -> String {
        paths.map { "'" + $0.replacingOccurrences(of: "'", with: #"'\''"#) + "'" }.joined(separator: " ")
    }
}

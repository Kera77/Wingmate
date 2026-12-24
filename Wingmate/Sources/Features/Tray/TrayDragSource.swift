import AppKit
import SwiftUI

/// Dragging a file out of the tray (spec FT-12b, FT-20). The drag carries the file itself (a file
/// URL), so Finder, browsers and web mail (a Gmail attachment) all take it. Outside Wingmate a tray
/// file may be moved (Finder on the same disk moves it, and it leaves the tray) or copied; an
/// attached folder's file is only copied. Inside Wingmate a move is offered too, so the side strips
/// take the file without the green "+" (spec FT-31); they never move it.
enum TrayDragOut {
    nonisolated static func operations(move: Bool, outside: Bool) -> NSDragOperation {
        outside && !move ? .copy : [.copy, .move]
    }

    /// True when the drag took the file away (it is no longer where it was).
    nonisolated static func tookFile(_ url: URL, exists: (URL) -> Bool = {
        FileManager.default.fileExists(atPath: $0.path)
    }) -> Bool {
        !exists(url)
    }
}

/// The source of one drag; kept alive until the drag ends, even if the panel closes meanwhile.
@MainActor
final class TrayDragOutSession: NSObject, NSDraggingSource {
    private static var running: Set<TrayDragOutSession> = []

    let url: URL
    let move: Bool
    let moved: @MainActor () -> Void

    init(url: URL, move: Bool, moved: @escaping @MainActor () -> Void) {
        self.url = url
        self.move = move
        self.moved = moved
        super.init()
        Self.running.insert(self)
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        TrayDragOut.operations(move: move, outside: context == .outsideApplication)
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        Self.running.remove(self)
        TrayDragSides.shared.ended()
        guard operation != [] else { return }
        if move && TrayDragOut.tookFile(url) {
            moved()
            DiagnosticsLog.append("tray", "file moved out")
        } else {
            DiagnosticsLog.append("tray", "file copied out")
        }
    }
}

/// Over a tray cell: a drag starts the file promise; clicks go to `click` (1 or 2, with its modifier keys); right
/// clicks fall through to the cell's context menu.
struct TrayDragSource: NSViewRepresentable {
    let url: URL
    let move: Bool
    let moved: @MainActor () -> Void
    let click: (Int, NSEvent.ModifierFlags) -> Void

    func makeNSView(context: Context) -> TrayDragSourceView {
        let view = TrayDragSourceView()
        update(view)
        return view
    }

    func updateNSView(_ nsView: TrayDragSourceView, context: Context) {
        update(nsView)
    }

    private func update(_ view: TrayDragSourceView) {
        view.url = url
        view.move = move
        view.moved = moved
        view.click = click
    }
}

final class TrayDragSourceView: NSView {
    var url: URL?
    var move = false
    var moved: @MainActor () -> Void = {}
    var click: (Int, NSEvent.ModifierFlags) -> Void = { _, _ in }

    private var downEvent: NSEvent?

    override func hitTest(_ point: NSPoint) -> NSView? {
        // Right clicks belong to the SwiftUI context menu underneath.
        if let type = NSApp.currentEvent?.type, type == .rightMouseDown || type == .rightMouseUp { return nil }
        return super.hitTest(point)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        downEvent = event
    }

    override func mouseDragged(with event: NSEvent) {
        guard let downEvent, let url else { return }
        let start = downEvent.locationInWindow
        let now = event.locationInWindow
        guard hypot(now.x - start.x, now.y - start.y) > 3 else { return }
        self.downEvent = nil
        let source = TrayDragOutSession(url: url, move: move, moved: moved)
        let item = NSDraggingItem(pasteboardWriter: url as NSURL)
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        item.setDraggingFrame(NSRect(x: bounds.midX - 22, y: bounds.midY - 22, width: 44, height: 44), contents: icon)
        beginDraggingSession(with: [item], event: downEvent, source: source)
        // Convert and AirDrop open beside the panel (spec FT-29).
        TrayDragSides.shared.began(url)
    }

    override func mouseUp(with event: NSEvent) {
        guard downEvent != nil else { return }
        downEvent = nil
        click(event.clickCount, event.modifierFlags)
    }
}

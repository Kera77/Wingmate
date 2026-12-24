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

/// What one drag takes: the file under the pointer, or all the picked ones (spec FT-66).
struct TrayDrag {
    let urls: [URL]
    /// Tray files may move out; an attached folder's are only copied.
    var move = false
    /// The files the drag took away from their place.
    var left: @MainActor ([URL]) -> Void = { _ in }
}

/// The source of one drag; kept alive until the drag ends, even if the panel closes meanwhile.
@MainActor
final class TrayDragOutSession: NSObject, NSDraggingSource {
    private static var running: Set<TrayDragOutSession> = []

    private let drag: TrayDrag
    /// Still where they were.
    private var staying: [URL]

    init(_ drag: TrayDrag) {
        self.drag = drag
        staying = drag.urls
        super.init()
        Self.running.insert(self)
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        TrayDragOut.operations(move: drag.move, outside: context == .outsideApplication)
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        Self.running.remove(self)
        TrayDragSides.shared.ended()
        guard operation != [] else { return }
        guard drag.move else { return DiagnosticsLog.append("tray", "files copied out") }
        letGo()
        guard !staying.isEmpty, operation == .move else { return }
        // The Finder may still be moving the last of several.
        Task {
            try? await Task.sleep(for: .seconds(2))
            letGo()
        }
    }

    /// Each file by itself: only what really left its place leaves the tray (spec FT-66).
    private func letGo() {
        let gone = staying.filter { TrayDragOut.tookFile($0) }
        staying.removeAll(where: gone.contains)
        if !gone.isEmpty { drag.left(gone) }
        DiagnosticsLog.append("tray", "files out: \(gone.count) moved, \(staying.count) stayed")
    }
}

/// Over a tray cell: a drag starts the file promise; clicks go to `click` (1 or 2, with its modifier keys); right
/// clicks fall through to the cell's context menu.
struct TrayDragSource: NSViewRepresentable {
    let drag: () -> TrayDrag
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
        view.drag = drag
        view.click = click
    }
}

final class TrayDragSourceView: NSView {
    var drag: () -> TrayDrag = { TrayDrag(urls: []) }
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
        guard let downEvent else { return }
        let start = downEvent.locationInWindow
        let now = event.locationInWindow
        guard hypot(now.x - start.x, now.y - start.y) > 3 else { return }
        self.downEvent = nil
        let drag = drag()
        guard !drag.urls.isEmpty else { return }
        let items = drag.urls.enumerated().map { index, url in
            let item = NSDraggingItem(pasteboardWriter: url as NSURL)
            // A small pile; from the fifth on they lie on each other.
            let shift = CGFloat(min(index, 4)) * 4
            item.setDraggingFrame(
                NSRect(x: bounds.midX - 22 + shift, y: bounds.midY - 22 - shift, width: 44, height: 44), contents: TrayIcons.icon(for: url)
            )
            return item
        }
        beginDraggingSession(with: items, event: downEvent, source: TrayDragOutSession(drag))
        // Convert and AirDrop open beside the panel (spec FT-29).
        TrayDragSides.shared.began(drag.urls)
    }

    override func mouseUp(with event: NSEvent) {
        guard downEvent != nil else { return }
        downEvent = nil
        click(event.clickCount, event.modifierFlags)
    }
}

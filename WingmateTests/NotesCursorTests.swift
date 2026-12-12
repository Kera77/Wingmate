import AppKit
import SwiftUI
import Testing
@testable import Wingmate

/// The pointer over the open Notes (spec D-59, J-25).
@MainActor
struct NotesCursorTests {
    @Test func theLineResizesAndTheTextHasTheTextCursor() {
        let store = NotesStore(defaults: UserDefaults(suiteName: "WingmateTests-\(UUID().uuidString)") ?? .standard)
        let folder = NotesFolder(id: "f", name: "Notes", account: "iCloud")
        store.setLoadedState(folders: [folder], notes: [], selection: .draft, text: "a")
        let size = NSSize(width: 545, height: 280)
        let panel = NotchPanel(contentRect: NSRect(origin: .zero, size: size))
        let hosting = FirstMouseHostingView(
            rootView: NotesWorkspaceView(store: store, isActive: false).frame(width: size.width, height: size.height)
        )
        panel.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        // The module's width is read in the first pass, the sides follow it in the next.
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        hosting.layoutSubtreeIfNeeded()
        func cursor(at x: CGFloat) -> NSCursor? {
            PanelCursor.cursor(at: panel.convertPoint(toScreen: NSPoint(x: x, y: 60)), in: panel)
        }
        let line = NotesWorkspaceView.sidebarWidth(for: size.width, share: UserDefaults.standard.double(forKey: NotesDivider.shareKey))
        #expect(cursor(at: line - 20) == nil)
        #expect(cursor(at: line) === NSCursor.resizeLeftRight)
        #expect(cursor(at: line + 40) === NSCursor.iBeam)
    }

    /// Arrow over a circle and everywhere over a read-only note (spec J-29, J-30).
    @Test func theCircleAndAReadOnlyNoteHaveTheArrow() throws {
        let view = RichNoteTextView(usingTextLayoutManager: false)
        view.frame = NSRect(x: 0, y: 0, width: 300, height: 100)
        view.textStorage?.setAttributedString(RichNoteFormat.plain("○ milk and bread"))
        let layout = try #require(view.layoutManager)
        let container = try #require(view.textContainer)
        let circle = layout.boundingRect(forGlyphRange: NSRange(location: 0, length: 1), in: container)
        let onCircle = NSPoint(x: circle.midX + view.textContainerOrigin.x, y: circle.midY + view.textContainerOrigin.y)
        let onText = NSPoint(x: onCircle.x + 60, y: onCircle.y)
        #expect(view.panelCursor(at: onCircle) === NSCursor.arrow)
        #expect(view.panelCursor(at: onText) === NSCursor.iBeam)
        view.isReadOnly = true
        #expect(view.panelCursor(at: onText) === NSCursor.arrow)
        #expect(!PanelCursor.isEditableText(view.embedInScrollView()))
    }

    /// A container that does not clip never hides the zone in it, one that clips does (spec D-61).
    @Test func onlyClippingContainersCutTheZone() {
        let panel = NotchPanel(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100))
        let container = NSView(frame: NSRect(x: 50, y: 0, width: 1, height: 100))
        container.addSubview(ResizeCursorZone.Zone(frame: NSRect(x: -5, y: 0, width: 11, height: 100)))
        panel.contentView?.addSubview(container)
        let point = panel.convertPoint(toScreen: NSPoint(x: 47, y: 50))
        #expect(PanelCursor.cursor(at: point, in: panel) === NSCursor.resizeLeftRight)
        container.clipsToBounds = true
        #expect(PanelCursor.cursor(at: point, in: panel) == nil)
    }
}

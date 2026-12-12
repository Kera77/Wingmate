import AppKit
import SwiftUI

extension NotchController {
    /// The current module's page as a picture, at 1× to keep it small (spec M-20).
    func snapshotPage(in hosting: NSView) -> NSImage? {
        guard model.isExpanded, !model.isShowingNotifications, let window = hosting.window else { return nil }
        let geometry = model.geometry
        let panel = hosting.convert(window.convertFromScreen(geometry.rect(for: model.openSize)), from: nil)
        // The page: the open panel below its top row (the hosting view is flipped).
        var rect = panel.integral
        let top = geometry.menuBarHeight
        if hosting.isFlipped { rect.origin.y += top }
        rect.size.height -= top
        guard rect.width >= 1, rect.height >= 1,
              let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: Int(rect.width), pixelsHigh: Int(rect.height),
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
              )
        else { return nil }
        rep.size = rect.size
        hosting.cacheDisplay(in: rect, to: rep)
        let image = NSImage(size: rect.size)
        image.addRepresentation(rep)
        return image
    }
}

// MARK: - Hover polling

extension NotchController {
    /// While open, poll the pointer: mouse-moved events aren't reliably delivered to a
    /// non-key panel, and polling only runs while the panel is open.
    func startHoverTimer() {
        guard hoverTimer == nil else { return }
        hoverTimer = RepeatingTimer.start(every: 0.05) { [weak self] in self?.pointerMoved() }
    }

    /// The enlarged meeting view, left by the pointer (spec J-20).
    func shrinkMeetingNote() {
        guard model.isExpanded, model.showsMeetingNote, NSEvent.pressedMouseButtons == 0 else { return }
        // A drag let go outside the panel may never report its end: the size would stay for good.
        if model.resizingSize != nil, !keepOpenZone.contains(NSEvent.mouseLocation) { model.endResize() }
        let wasInside = model.meetingNote.leftAt == nil
        let isInside = keepOpenZone.contains(NSEvent.mouseLocation) || OpenMenus.isOpen
        let shrinks = model.meetingNoteShrinks(pointerInside: isInside)
        if wasInside, model.meetingNote.leftAt != nil {
            // Looked at again even if neither the timer nor the mouse asks.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) { [weak self] in self?.shrinkMeetingNote() }
        }
        guard shrinks else { return }
        DiagnosticsLog.append("notch", "meeting view back to its low size")
        withAnimation(Self.animation) { model.setMeetingNoteSize(nil) }
    }

    func stopHoverTimer() {
        hoverTimer?.invalidate()
        hoverTimer = nil
    }
}

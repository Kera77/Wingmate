import AppKit
import SwiftUI

// MARK: - Screenshot editor (spec SH-6, SH-7, SH-11)

extension NotchController {
    /// While the sound bar shows, its buttons take clicks; the notch does not open (spec SH-36).
    func handleRecordingPrompt(at point: CGPoint) -> Bool {
        guard !model.isExpanded, screenshots.audioPrompt != nil else { return false }
        let inside = model.geometry.keepOpenZone(for: model.geometry.recordingPromptSize).contains(point)
        if panel.ignoresMouseEvents == inside { panel.ignoresMouseEvents = !inside }
        return true
    }

    /// Over the pop-up of a shot just made, the notch opens with the editor.
    func handleScreenshotPeek(at point: CGPoint) -> Bool {
        guard !model.isExpanded, let shot = screenshots.peek, !shot.isVideo,
              model.geometry.keepOpenZone(for: model.geometry.screenshotPeekSize).contains(point)
        else { return false }
        // With swipe drop-downs it waits for a swipe down or a click (spec DS-4, SH-26): the
        // panel takes the click instead of letting it through.
        if peeksWaitForSwipe {
            if panel.ignoresMouseEvents { panel.ignoresMouseEvents = false }
            return true
        }
        openScreenshotEditor(shot.url, fromPeek: true)
        return true
    }

    func openScreenshotEditor(_ url: URL, fromPeek: Bool) {
        guard ScreenshotFiles.isEditable(url), let editor = ScreenshotEditor(url: url, tools: screenshots.settings.tools) else {
            NSWorkspace.shared.open(url)
            return
        }
        screenshots.clearPeek()
        // In a window of its own (spec SH-22).
        if screenshots.settings.editorInWindow {
            ScreenshotEditorWindows.shared.open(editor, settings: screenshots.settings)
            return
        }
        hideStrip()
        setHoveredIndicator(nil)
        setHoveredBadge(nil)
        if !model.isExpanded { expand() }
        editor.displayScale = panel.backingScaleFactor
        withAnimation(Self.animation) { model.setEditor(editor, closesNotch: fromPeek || !model.isExpanded) }
        // The editor types text and takes ⌘Z: the panel needs the keyboard.
        panel.allowsKey = true
        if let front = NSWorkspace.shared.frontmostApplication, front.processIdentifier != getpid() {
            model.appBeforeEditor = front
        }
        NSApp.activate()
        panel.makeKey()
    }

    func closeScreenshotEditor() {
        ColorPanelBridge.shared.editorClosed()
        let closesNotch = model.editorClosesNotch
        withAnimation(Self.animation) { model.setEditor(nil) }
        if closesNotch { collapse() }
        // The app from before gets the keyboard back for real; otherwise its caret blinks but
        // typing only beeps until it is clicked (spec SH-7b).
        let before = model.appBeforeEditor
        model.appBeforeEditor = nil
        if closesNotch || !model.wantsKeyboard {
            panel.makeFirstResponder(nil)
            panel.allowsKey = model.wantsKeyboard && model.isExpanded
            panel.resignKey()
            if let before, !before.isTerminated {
                before.activate()
            } else {
                NSApp.deactivate()
            }
        }
    }
    /// Another app was clicked while the editor stays open: closing it later gives the keyboard
    /// to that app (spec SH-42).
    func noteAppBesideEditor() {
        Task { [weak self] in
            // Let the click activate its app first.
            try? await Task.sleep(for: .milliseconds(120))
            guard let self, self.model.editor != nil,
                  let front = NSWorkspace.shared.frontmostApplication, front.processIdentifier != getpid()
            else { return }
            self.model.appBeforeEditor = front
        }
    }
}

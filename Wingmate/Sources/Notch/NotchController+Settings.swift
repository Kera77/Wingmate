import AppKit
import SwiftUI

extension NotchController {
    // MARK: - Settings (spec C-1…C-3)

    func settingsButtonPressed() {
        switch settings.settingsPresentation {
        case .window:
            collapse()
            openSettings()
        case .notch:
            let showing = !model.isShowingSettings
            withAnimation(Self.animation) { model.setShowingSettings(showing) }
            // The settings stay open while you work in them, until a click outside (spec C-6).
            model.holdsForSettings = showing
            if showing { watchClicksOutsideSettings() }
        }
    }

    /// The quick toggles' top-row button: their page on or off (spec QT-6).
    func togglesButtonPressed() {
        let showing = !model.isShowingToggles
        if showing, model.isShowingSettings { model.holdsForSettings = false }
        withAnimation(Self.animation) { model.setShowingToggles(showing) }
    }

    /// From the muted microphone's or Keep Awake's hover row: the notch opens on the toggles (spec QT-9).
    func openToggles() {
        hideStrip()
        if model.isPreview { openFully() } else { expand() }
        withAnimation(Self.animation) { model.setShowingToggles(true) }
    }

    /// A click in another app closes the settings, or a reply being typed, that hold the panel
    /// open (spec C-6, E-21).
    func watchClicksOutsideSettings() {
        guard settingsClickMonitor == nil else { return }
        settingsClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.stopWatchingClicksOutsideSettings()
                let held = self.model.holdsForSettings || self.model.holdsForTyping || self.model.holdsForReply
                guard held, self.model.isExpanded, self.model.editor == nil else { return }
                self.model.holdsForSettings = false
                self.model.holdsForTyping = false
                self.model.holdsForReply = false
                if !self.model.isPinned { self.collapse() }
            }
        }
    }

    func stopWatchingClicksOutsideSettings() {
        if let settingsClickMonitor { NSEvent.removeMonitor(settingsClickMonitor) }
        settingsClickMonitor = nil
    }

    /// The panel takes keyboard focus only for the settings and the calculator. Opening by
    /// hover never steals focus from the app being used: then a click into the panel does it.
    func updateKeyboardFocus() {
        guard !callIsShown else { return }
        let wantsKeyboard = model.wantsKeyboard
        let openedJustNow = model.isExpanded && !wasExpanded
        wasExpanded = model.isExpanded
        guard wantsKeyboard != panel.allowsKey else { return }
        panel.allowsKey = wantsKeyboard
        if !wantsKeyboard, model.isExpanded, !openedJustNow {
            // Switched off a typing module: handing the keys over (app activation, the panel
            // ordered out and in) would jolt the slide, so it comes after it (spec N-25).
            giveKeyboardBackAfterSlide()
        } else if !wantsKeyboard {
            giveKeyboardBack()
        } else if model.isShowingSettings || !openedJustNow || typesAtOnce || settings.focusFollowsMouse {
            // The calculator and the terminal take typing right away, even when opened by hover
            // (spec SZ-10, TE-10); with focus following the mouse, so does every module (spec F-15).
            panel.makeKey()
        }
    }

    private var typesAtOnce: Bool {
        !model.isShowingNotifications && [.calculator, .terminal].contains(model.currentFeature)
    }

    private func giveKeyboardBackAfterSlide() {
        guard !keyboardBackPending else { return }
        keyboardBackPending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.slideDuration) { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.keyboardBackPending = false
                // Back on a typing module meanwhile: it keeps the keys.
                guard !self.model.wantsKeyboard || !self.model.isExpanded else { return }
                self.giveKeyboardBack()
            }
        }
    }

    /// How long a module switch's slide takes (the spring's response, a little more).
    static let slideDuration: TimeInterval = 0.28

    /// resignKey() only reports; the app in front gets its key window back for real, or its
    /// window stayed half active (e.g. VS Code did not scroll) (spec F-15).
    ///
    /// The app in front may count as active while the panel has the keys: activating it again
    /// did nothing, and its caret blinked while typing beeped until a click. Wingmate steps back
    /// and the panel lets go for real (spec F-15c).
    func giveKeyboardBack(evenIfNotKey: Bool = false) {
        guard panel.isKeyWindow || evenIfNotKey else { return }
        // Switching a Focus through Control Center: an app switch would close it (spec FC-7).
        guard !ControlCenterFocus.isWorking else { return }
        panel.makeFirstResponder(nil)
        guard let front = NSWorkspace.shared.frontmostApplication, front.processIdentifier != getpid() else {
            NSApp.deactivate()
            return
        }
        DiagnosticsLog.append("focus", "keyboard back to \(front.bundleIdentifier ?? "?") (wingmate active: \(NSApp.isActive))")
        // Activating `front` does nothing when macOS already counts it in front, even while
        // Wingmate thinks itself active too; Wingmate stepping back hands the keys over for real.
        // One hand-over at a time: focus following the mouse asks again on every move (spec N-32).
        guard !keyboardBackInFlight else { return }
        keyboardBackInFlight = true
        let openingsBefore = openings
        if !NSApp.isActive { NSApp.activate() }
        DispatchQueue.main.async { [weak self] in
            self?.keyboardBackInFlight = false
            // Opened again on a typing module meanwhile (a shortcut pressed quickly twice): it
            // keeps the keys, and the panel is not taken off the screen under it (spec AI-20).
            // Not the screenshot editor: it stays open while you type elsewhere (spec SH-42).
            if let self, self.model.isExpanded, self.model.wantsKeyboard, self.model.editor == nil { return }
            // Closed and opened again meanwhile (quick hover or shortcut): the panel is not taken
            // off the screen while it opens, or it stayed an empty grey glass; the next close
            // hands the keys over (spec N-32).
            if let self, self.model.isExpanded, self.openings != openingsBefore {
                DiagnosticsLog.append("focus", "keyboard back skipped: opened again")
                return
            }
            NSApp.deactivate()
            front.activate()
            // A non-activating panel may stay key after all: taking it off the screen for a
            // moment is what makes it let go.
            if let self, self.panel.isKeyWindow {
                self.panel.orderOut(nil)
                self.restackGlass()
                self.redrawContent()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                MainActor.assumeIsolated {
                    let now = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "?"
                    let key = self?.panel.isKeyWindow == true
                    DiagnosticsLog.append("focus", "after: front=\(now) wingmate active=\(NSApp.isActive) panel key=\(key)")
                }
            }
        }
    }

    /// A click in the Wings, or on a notice beside the closed notch, never keeps the keyboard:
    /// if it made Wingmate active or the panel key, the app in front gets it back for real
    /// (spec PV-45, F-15c).
    func keyboardBackAfterWingsClick() {
        guard !model.wantsKeyboard, !model.isExpanded || model.isPreview else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            MainActor.assumeIsolated {
                // Not after the drop-down's New task: its field is about to take the keys (spec R-43).
                guard let self, !self.model.wantsKeyboard, !self.reminders.focusesNewTask,
                      NSApp.isActive || self.panel.isKeyWindow else { return }
                DiagnosticsLog.append("focus", "wings click: wingmate active=\(NSApp.isActive) panel key=\(self.panel.isKeyWindow)")
                self.giveKeyboardBack(evenIfNotKey: true)
            }
        }
    }

    /// A click in another app while the panel has the keyboard: that app gets it, for real. The
    /// panel never activates Wingmate, so the clicked app, already in front, would show its caret
    /// while the keys still came here (spec F-15b).
    func clickedInAnotherApp() {
        // The screenshot editor stays (spec SH-42); picking a colour from another app keeps the keys (SH-41).
        if model.editor != nil {
            if ColorPanelBridge.shared.isOpenForEditor { return }
            noteAppBesideEditor()
        }
        guard panel.isKeyWindow else { return }
        Task { [weak self] in
            // Let the click activate its app first, so that one gets the keyboard back.
            try? await Task.sleep(for: .milliseconds(120))
            self?.giveKeyboardBack()
        }
    }

    /// A reply field opened by a click takes typing at once, even when the panel opened by hover
    /// (spec E-27).
    func takeKeyboardForReply() {
        guard model.isExpanded, model.wantsKeyboard else { return }
        panel.allowsKey = true
        if AppInfo.isDevWindow, !NSApp.isActive { NSApp.activate() } // Dev: keys only while active (spec U-17).
        panel.makeKey()
    }

    /// Focus follows the mouse onto the open notch too, when the pointer comes back (spec F-15).
    func followFocusOntoNotch() {
        guard settings.focusFollowsMouse, model.isExpanded, model.wantsKeyboard, panel.allowsKey, !panel.isKeyWindow,
              NSEvent.pressedMouseButtons == 0, keepOpenZone.contains(NSEvent.mouseLocation)
        else { return }
        panel.makeKey()
    }
}

// MARK: - Space switch (spec N-10, N-39)

extension NotchController {
    /// Drawing in from both sides, as the swipe starts.
    static let gatherDuration: TimeInterval = 0.1
    static let gatherAnimation = Animation.easeIn(duration: gatherDuration)
    /// The Space change unfolds it; with none (a swipe pulled back) it unfolds this long after the lift.
    static let holdAfterLift: TimeInterval = 0.7
    static let unfoldAnimation = Animation.easeOut(duration: 0.15)
    /// If the end of the swipe is missed, the notch unfolds by itself after this long.
    static let gatherTimeout: TimeInterval = 2.5

    /// When to unfold after the fingers lifted, counted from now: the drawing-in always
    /// finishes, then the notch holds a moment while the Spaces slide.
    static func unfoldDelay(sinceGatherStarted elapsed: TimeInterval) -> TimeInterval {
        max(gatherDuration - elapsed, 0) + holdAfterLift
    }

    /// The Space-switching swipe started: whatever stands beside the closed notch is drawn in.
    func spaceSwipeBegan() {
        guard !model.isExpanded, !callIsShown, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        gatherStarted = Date()
        withAnimation(Self.gatherAnimation) { model.setGathered(true) }
        scheduleUnfold(after: Self.gatherTimeout)
    }

    /// The fingers lifted: unfold so that it is over when the Spaces stop sliding.
    func spaceSwipeLifted() {
        guard model.isGathered else { return }
        let elapsed = gatherStarted.map { Date().timeIntervalSince($0) } ?? Self.gatherDuration
        scheduleUnfold(after: Self.unfoldDelay(sinceGatherStarted: elapsed))
    }

    /// Unfolds now (the Space changed, or the swipe's end was missed).
    func spaceSwipeEnded() {
        if model.isGathered, let started = gatherStarted {
            // How long the switch took, to tune the timing (spec N-39).
            DiagnosticsLog.append("spaces", "notch unfolds \(Int(Date().timeIntervalSince(started) * 1000)) ms after the swipe began")
        }
        gatherTask?.cancel()
        gatherTask = nil
        gatherStarted = nil
        guard model.isGathered else { return }
        withAnimation(Self.unfoldAnimation) { model.setGathered(false) }
    }

    private func scheduleUnfold(after delay: TimeInterval) {
        gatherTask?.cancel()
        gatherTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            self?.spaceSwipeEnded()
        }
    }
}

// MARK: - Shrinking under the pointer (spec N-20)

extension NotchController {
    /// The panel got smaller (a tab or module with a smaller size was picked) while the pointer
    /// was inside: the former area keeps counting as inside, so the panel does not close.
    func keepShrunkArea(_ before: CGRect?) {
        guard let before, model.isExpanded else { return }
        let now = keepOpenZone
        let pointer = NSEvent.mouseLocation
        guard Self.shrank(from: before, to: now), before.contains(pointer), !now.contains(pointer) else { return }
        stickyZone = stickyZone.map { $0.union(before) } ?? before
    }

    /// The area before the change is kept at once; the new state is looked at on the next run loop turn.
    func observeModel() {
        followQuickLook()
        let before = ZoneBeforeChange()
        settingsObserver = observeChanges { [weak self] in
            guard let self else { return }
            _ = self.model.wantsKeyboard
            _ = self.model.isExpanded
            _ = self.model.isShowingSettings
            _ = self.model.currentFeature
            _ = self.keepOpenZone
        } willChange: { [weak self] in
            before.zone = self?.model.isExpanded == true ? self?.keepOpenZone : nil
        } onChange: { [weak self] in
            self?.updateKeyboardFocus()
            self?.keepShrunkArea(before.zone)
        }
    }

    nonisolated static func shrank(from before: CGRect, to now: CGRect) -> Bool {
        now.width < before.width - 0.5 || now.height < before.height - 0.5
    }
}

// MARK: - Beeper tab size (spec BP-1d)

extension NotchController {
    /// With the chat list closed the Beeper tab is as small as Google Chat's.
    func observeBeeperList(_ beeper: BeeperService) {
        model.beeperListOpen = beeper.showsChatList
        beeperListObserver = observeChanges { [beeper] in _ = beeper.showsChatList } onChange: { [weak self, beeper] in
            guard let self, self.model.beeperListOpen != beeper.showsChatList else { return }
            withAnimation(Self.animation) { self.model.beeperListOpen = beeper.showsChatList }
        }
    }
}

// MARK: - A task's details in the whole notch (spec R-31)

extension NotchController {
    /// The Beeper list and a task's details change the module's size (spec BP-1d, R-31).
    func observeModuleSizes(_ services: AppServices) {
        observeBeeperList(services.beeper)
        observeReminderEditing(services.reminders)
        model.requestHelpLink = { [weak self] in self?.openHelpLink($0) }
    }

    /// The "i" of a task opens its details: the notch grows around them, and back after Done or Cancel.
    func observeReminderEditing(_ reminders: RemindersStore) {
        model.isEditingReminder = reminders.editingID != nil
        model.reminderEditorContentHeight = reminders.editorContentHeight
        reminderEditObserver = observeChanges { [reminders] in
            _ = reminders.editingID
            _ = reminders.editorContentHeight
        } onChange: { [weak self, reminders] in
            let editing = reminders.editingID != nil
            let height = reminders.editorContentHeight
            guard let self, self.model.isEditingReminder != editing || self.model.reminderEditorContentHeight != height else { return }
            // The notch follows the fields as they grow (a date's calendar opens) (spec R-32), at
            // once: the system draws the glass darker for as long as its size animates (spec R-35).
            var atOnce = Transaction(animation: nil)
            atOnce.disablesAnimations = true
            withTransaction(atOnce) {
                self.model.isEditingReminder = editing
                self.model.reminderEditorContentHeight = height
            }
        }
    }
}

// MARK: - Tray preview (spec FT-8b)

extension NotchController {
    /// While a tray file's Quick Look shows, the notch stays; when it ends, the next click
    /// outside closes the notch, not the pointer leaving.
    func followQuickLook() {
        let previous = TrayQuickLook.shared.shownChanged
        TrayQuickLook.shared.shownChanged = { [weak self] shown in
            previous(shown)
            guard let self, self.model.isExpanded else { return }
            self.model.holdsForPreview = shown
            if !shown {
                self.model.holdsForTyping = true
                self.watchClicksOutsideSettings()
            }
        }
    }
}

/// The keep-open area just before the panel's state changed (spec N-20).
@MainActor
private final class ZoneBeforeChange {
    var zone: CGRect?
}

extension NotchController {
    /// The glass always stays under the panel: ordering the windows out and in may leave it on
    /// top, where it greys the whole module out (spec AI-20).
    func restackGlass() {
        panel.removeChildWindow(glassPanel)
        glassPanel.orderFrontRegardless()
        panel.orderFrontRegardless()
        panel.addChildWindow(glassPanel, ordered: .below)
    }

    /// On opening, the content's window is on screen and the glass under it; otherwise the module
    /// showed only an empty grey glass (spec N-32).
    func keepContentOnTop() {
        let order = NSWindow.windowNumbers(options: []) ?? []
        let content = order.firstIndex(of: NSNumber(value: panel.windowNumber))
        let glass = order.firstIndex(of: NSNumber(value: glassPanel.windowNumber))
        let glassOnTop = if let content, let glass { glass < content } else { false }
        guard !panel.isVisible || content == nil || glassOnTop else { return }
        DiagnosticsLog.append("focus", "content window restored (visible: \(panel.isVisible), glass on top: \(glassOnTop))")
        restackGlass()
        redrawContent()
    }

    /// Back on the screen the content draws again at once, not only at its next change.
    func redrawContent() {
        panel.contentView?.needsDisplay = true
        panel.contentView?.needsLayout = true
        panel.displayIfNeeded()
    }
}

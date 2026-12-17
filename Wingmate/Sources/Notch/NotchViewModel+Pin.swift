import Foundation

extension NotchViewModel {
    /// Pins the panel for the module just opened; it lets go once another module shows (spec SC-2, SC-15).
    func pin(by feature: FeatureID) {
        isPinned = true
        pinnedBy = settings.hostFeature(of: feature)
    }

    /// Another module than the one that pinned the panel: the pin goes (spec SC-15). Tabs of a
    /// merged module are the same module (spec MG-1).
    func releaseModulePin() {
        guard isPinned, let pinnedBy, settings.hostFeature(of: currentFeature) != pinnedBy else { return }
        isPinned = false
    }

    /// A module marked Pin chosen in the open panel pins it too, so the lock shows it (spec SC-18).
    func pinChosenModule() {
        // Reminders pins only from the drop-down's New task (spec R-45).
        guard isExpanded, !isPreview, !isPinned, currentFeature != .reminders,
              pinsModule(settings.hostFeature(of: currentFeature)) else { return }
        pin(by: currentFeature)
    }
}

extension NotchViewModel {
    /// The panel needs keyboard focus: for the settings' controls and for typing calculations.
    var wantsKeyboard: Bool {
        // The screenshot editor types text and takes ⌘Z and Esc (spec SH-7).
        if editor != nil { return true }
        guard !isShowingOverlayPage else { return false }
        return isExpanded && !isPreview && (isShowingNotifications ? notificationsCanReply
            : isShowingSettings || Self.typingFeatures.contains(currentFeature)
                || currentFeature == .calendar && CalendarBooking.shared.draft != nil
                || currentFeature == .home && (HomeTileSettings.shared.hasFields || isTileDrawerOpen))
    }

    /// Modules that take the keyboard (text fields, Space for Quick Look).
    static let typingFeatures: Set<FeatureID> = [
        .calculator, .notes, .reminders, .notifications, .claudeChat, .clipboard, .tray, .terminal, .appleShortcuts, .tools,
        .search
    ]
}

extension NotchViewModel {
    var isShowingOverlayPage: Bool {
        (isShowingClipboardPicker && !isClipboardInline) || isShowingDropZone || isShowingSwitcher || editor != nil || !whatsNew.isEmpty
            || showsTour
    }
}

extension NotchViewModel {
    /// Anything that keeps the open panel from closing when the pointer leaves.
    var keepsOpen: Bool {
        isPinned || isHeldByClick || holdsForPreview || isShowingClipboardPicker || editor != nil || showsTour
            || holdsForMyDay && currentFeature == .myDay
    }
}

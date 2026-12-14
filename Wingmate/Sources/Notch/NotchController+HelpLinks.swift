import SwiftUI

// MARK: - Help answers' buttons and the way back (spec AI-37, AI-38)

extension NotchController {
    /// A Wingmate Help answer's button (spec AI-37): the settings on that page, in the notch or
    /// in their window, or the module; a chip there leads back to the Help (spec AI-38).
    func openHelpLink(_ link: HelpLink) {
        DiagnosticsLog.append("help", "open link: \(link.title)")
        switch link {
        case .module(let feature):
            guard settings.isEnabled(feature) else { return }
            withAnimation(Self.animation) { model.select(feature, exact: true) }
            HelpReturn.shared.went(to: link) { [weak self] in self?.backToHelp() }
        case .settings(let tab):
            let inWindow = showSettings(on: tab)
            HelpReturn.shared.went(to: link, inWindow: inWindow) { [weak self] in self?.backToHelp() }
        }
    }

    /// Settings on that page, in the notch or in their window. True when in the window.
    @discardableResult
    func showSettings(on tab: SettingsTab) -> Bool {
        UserDefaults.standard.set(tab.rawValue, forKey: "settingsLastTab")
        switch settings.settingsPresentation {
        case .window:
            collapse()
            openSettings()
            return true
        case .notch:
            withAnimation(Self.animation) { model.setShowingSettings(true) }
            model.holdsForSettings = true
            watchClicksOutsideSettings()
            return false
        }
    }

    /// A What's new line's settings button: What's new counts as seen and Settings opens on the
    /// line's page (spec WN-12).
    func openSettingsFromWhatsNew(_ tab: SettingsTab) {
        WhatsNewProgress(defaults: settings.defaults).markSeen(AppInfo.version)
        DiagnosticsLog.append("onboarding", "whats new: settings \(tab.rawValue)")
        notices.dismissWhatsNew()
        withAnimation(Self.animation) { model.showWhatsNew([]) }
        showSettings(on: tab)
    }

    /// Back on the AI module with the Help conversation as it was (spec AI-38).
    func backToHelp() {
        if !model.isExpanded { open(.claudeChat, pinned: false) }
        withAnimation(Self.animation) { model.select(.claudeChat, exact: true) }
    }
}

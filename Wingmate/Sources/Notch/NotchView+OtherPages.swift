import SwiftUI

extension NotchView {
    /// The modules morePage leaves: My Day, Shortcuts, Screen Time and Search (spec MD-1, AK-1, SY-21, SF-1).
    @ViewBuilder func otherPage(for feature: FeatureID) -> some View {
        switch feature {
        case .myDay: MyDayView(calendar: calendar, reminders: reminders, open: openModule)
        case .screenTime:
            ScreenTimeFeatureView(isActive: model.isExpanded && !model.isPreview && model.currentFeature == .screenTime)
        case .search: searchPage
        default: appleShortcutsPage
        }
    }

    private var searchPage: some View {
        SearchFeatureView(
            services: homeTileServices,
            isActive: model.isExpanded && !model.isPreview && !model.isShowingSettings && model.currentFeature == .search,
            actions: SearchActions(
                isEnabled: settings.isEnabled,
                open: { [model] feature in withAnimation(NotchController.animation) { model.select(feature, exact: true) } },
                showSettings: showSettingsPage, close: collapsePanel
            )
        )
    }

    /// A settings page picked in the search, in the notch or in their window (spec SF-6).
    private func showSettingsPage(_ tab: SettingsTab) {
        UserDefaults.standard.set(tab.rawValue, forKey: "settingsLastTab")
        if !model.isShowingSettings { toggleSettings() }
    }

    private var appleShortcutsPage: some View {
        AppleShortcutsFeatureView(
            store: .shared, isActive: model.isExpanded && !model.isPreview && model.currentFeature == .appleShortcuts,
            close: collapsePanel
        )
    }
}

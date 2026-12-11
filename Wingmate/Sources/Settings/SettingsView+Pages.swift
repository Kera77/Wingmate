import SwiftUI

extension SettingsView {
    /// One settings page, also shown by the tour's Full setup (spec OB-41, OB-42).
    @ViewBuilder func page(_ tab: SettingsTab) -> some View {
        switch tab {
        case .general:
            GeneralSettingsView(settings: settings, devices: devices, chat: chat, tasks: tasks, battery: battery, claudeUsage: claudeUsage)
        case .appearance:
            AppearanceSettingsView(settings: settings)
        case .features:
            FeatureSettingsView(settings: settings, shortcuts: shortcuts, switcher: switcher, alerts: notifications.preferences)
        case .focus, .tools, .menuBar, .permissions, .about, .switcher, .screenshots:
            otherPage(tab)
        default:
            modulePage(tab)
        }
    }

    /// The pages of single modules, split off to keep each switch small.
    @ViewBuilder private func modulePage(_ tab: SettingsTab) -> some View {
        switch tab {
        case .calendar:
            CalendarSettingsView(settings: settings, calendar: calendar)
        case .notifications:
            NotificationSettingsView(settings: settings, service: notifications, devices: devices)
        case .chats:
            ChatSettingsView(settings: settings, service: notifications, beeper: beeper)
        case .badges:
            BadgeSettingsView(service: badges)
        case .clipboard:
            ClipboardSettingsView(clipboard: clipboard)
        case .tray:
            TraySettingsView(tray: tray)
        case .automations:
            AutomationSettingsView(settings: settings)
        default:
            EmptyView()
        }
    }

    @ViewBuilder private func otherPage(_ tab: SettingsTab) -> some View {
        switch tab {
        case .switcher:
            if let switcher { SwitcherSettingsView(settings: switcher) }
        case .screenshots:
            if let screenshots { ScreenshotSettingsView(settings: screenshots) }
        case .focus:
            FocusSettingsView(settings: settings)
        case .tools:
            ToolsSettingsView()
        case .menuBar:
            MenuBarSettingsView(spacers: MenuBarSpacerService.shared)
        case .permissions:
            PermissionsSettingsView(notifications: notifications, settings: settings)
        case .about:
            AboutSettingsView(updates: updates, settings: settings, notifications: notifications)
        default:
            EmptyView()
        }
    }
}

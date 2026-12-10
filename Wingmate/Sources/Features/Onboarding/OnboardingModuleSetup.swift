import SwiftUI

/// Full setup: one module's switch and, once it is on, all its settings, the same views as in
/// Settings (spec OB-40, OB-41).
struct OnboardingModuleSetup: View {
    let feature: FeatureID
    let host: SettingsView
    /// The page's height under the title, for the settings that scroll.
    let height: CGFloat
    @State private var tab: SettingsTab?

    /// The module's own settings pages (spec OB-41).
    static func tabs(for feature: FeatureID) -> [SettingsTab] {
        switch feature {
        case .calendar: [.calendar]
        case .notifications: [.notifications, .chats, .badges]
        case .clipboard: [.clipboard]
        case .tray: [.tray]
        case .tools: [.tools]
        default: []
        }
    }

    private var isOn: Bool { host.settings.isSwitchedOn(feature) }
    private var tabs: [SettingsTab] { Self.tabs(for: feature) }
    private var hasSections: Bool {
        switch feature {
        case .claudeChat: true
        case .claudeUsage: host.claudeUsage != nil
        case .battery: host.battery != nil
        default: false
        }
    }

    private var hasMore: Bool { isOn && (!tabs.isEmpty || hasSections) }

    var body: some View {
        VStack(spacing: 10) {
            FeatureRow(
                feature: feature, settings: host.settings, shortcuts: host.shortcuts, alerts: host.notifications.preferences,
                isOpen: .constant(isOn),
                inSwipeRow: host.switcher.map { $0.moduleSwitcherOn && $0.moduleRow.contains(feature) } ?? false,
                inList: false
            )
            .padding(12)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.medium).fill(Theme.fill))
            if hasMore { more.frame(maxHeight: .infinity) }
        }
        .frame(height: hasMore ? max(height, 260) : nil, alignment: .top)
        .animation(Motion.quick, value: isOn)
    }

    @ViewBuilder private var more: some View {
        if !tabs.isEmpty {
            VStack(spacing: 6) {
                if tabs.count > 1 {
                    Picker("Settings", selection: Binding(get: { tab ?? tabs[0] }, set: { tab = $0 })) {
                        ForEach(tabs) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                host.page(tab ?? tabs[0])
                    .scrollContentBackground(.hidden)
            }
        } else {
            Form {
                switch feature {
                case .claudeChat: AISettingsSection(chat: host.chat)
                case .claudeUsage: if let usage = host.claudeUsage { ClaudeAccountsSection(usage: usage) }
                case .battery: if let battery = host.battery { LowBatterySettingsSection(battery: battery) }
                default: EmptyView()
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
        }
    }
}

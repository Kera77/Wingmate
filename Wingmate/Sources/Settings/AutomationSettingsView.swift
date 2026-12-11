import SwiftUI

/// Settings › Automations: "When… do…" rules (spec AU-1…AU-5).
struct AutomationSettingsView: View {
    @Bindable var service = AutomationService.shared
    let settings: AppSettings
    @State private var apps: [InstalledApp] = []
    @State private var shortcuts: [String] = []

    var body: some View {
        Form {
            Section {
                Toggle("Automations on", isOn: $service.isEnabled)
            } footer: {
                Text("Off, no rule runs; each keeps its own switch. Also among the Quick toggles and beside the notch.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            // Its own design on displays without a notch (spec D-56).
            Section {
                Picker("Design on external displays", selection: Bindable(DisplayLook.shared).externalDesign) {
                    Text("Same as the Mac").tag(NotchDesign?.none)
                    ForEach(NotchDesign.allCases, id: \.self) { Text($0.title).tag(NotchDesign?.some($0)) }
                }
            } footer: {
                Text("The notch on a display without a notch takes this design; the Mac's own display keeps the one "
                    + "set in Appearance. It switches by itself as the notch opens on the other display.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach($service.rules) { $rule in
                Section {
                    whenRows($rule).disabled(!service.isEnabled)
                    actionRows($rule).disabled(!service.isEnabled)
                } header: {
                    HStack {
                        sectionHeader("Rule", isOn: $rule.isOn)
                        Button(role: .destructive) {
                            service.rules.removeAll { $0.id == rule.id }
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                        .help("Delete this rule")
                        .accessibilityLabel("Delete this rule")
                    }
                }
            }
            Section {
                Button("Add rule") { service.rules.append(AutomationRule()) }
            } footer: {
                Text("Each rule runs once for each new event: apps already open, times already passed and meetings already "
                    + "under way when Wingmate starts do not count. A time or a meeting missed by more than 5 minutes "
                    + "(the Mac was asleep) is skipped.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .task {
            async let found = Task.detached { InstalledApps.scan() }.value
            async let names = Task.detached { ShortcutsApp.names() }.value
            (apps, shortcuts) = await (found, names)
            await FocusModeService.shared.loadMacListIfNeeded()
        }
    }

    @ViewBuilder private func whenRows(_ rule: Binding<AutomationRule>) -> some View {
        Picker("When", selection: rule.when) {
            ForEach(AutomationRule.When.allCases) { Text($0.title).tag($0) }
        }
        if rule.wrappedValue.when == .time {
            DatePicker("Time", selection: time(rule), displayedComponents: .hourAndMinute)
        } else if rule.wrappedValue.when.needsApp {
            choicePicker("App", value: rule.app, what: "an app", options: apps.map { ($0.bundleID, $0.name) })
        }
    }

    @ViewBuilder private func actionRows(_ rule: Binding<AutomationRule>) -> some View {
        Picker("Do", selection: rule.action) {
            ForEach(AutomationRule.Action.allCases) { Text($0.title).tag($0) }
        }
        .onChange(of: rule.wrappedValue.action) { rule.wrappedValue.target = "" }
        if let what = rule.wrappedValue.action.choice {
            choicePicker(" ", value: rule.target, what: what, options: options(for: rule.wrappedValue.action))
        }
    }

    private func options(for action: AutomationRule.Action) -> [(String, String)] {
        switch action {
        case .focusOn: FocusModeService.shared.modes.map { ($0.name, $0.name) }
        case .focusOff: []
        case .shortcut: shortcuts.map { ($0, $0) }
        case .module: FeatureID.allCases.filter(settings.isEnabled).map { ($0.rawValue, $0.title) }
        case .openApp: apps.map { ($0.bundleID, $0.name) }
        case .spencer: SpencerService.shared.layouts.map { ($0, $0) }
        }
    }

    /// Nothing chosen shows as "Choose …" and the rule does not run (spec AU-5).
    private func choicePicker(_ title: String, value: Binding<String>, what: String, options: [(String, String)]) -> some View {
        Picker(title, selection: value) {
            Text("Choose \(what)").tag("")
            // A saved choice not in the list (an app removed, a Focus renamed) still shows.
            if !value.wrappedValue.isEmpty, !options.contains(where: { $0.0 == value.wrappedValue }) {
                Text(value.wrappedValue).tag(value.wrappedValue)
            }
            ForEach(options, id: \.0) { Text($0.1).tag($0.0) }
        }
    }

    private func time(_ rule: Binding<AutomationRule>) -> Binding<Date> {
        Binding {
            AutomationClock.moment(minutes: rule.wrappedValue.minutes, on: Date()) ?? Date()
        } set: { date in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
            rule.wrappedValue.minutes = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        }
    }
}

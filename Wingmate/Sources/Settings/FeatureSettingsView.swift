import SwiftUI
import UniformTypeIdentifiers

/// Which modules are on, their order, menu bar icons and shortcuts, the module strip and the module
/// switcher (spec M-3, M-7, SC-1, SC-2, QS-13, QS-14).
struct FeatureSettingsView: View {
    @Bindable var settings: AppSettings
    var shortcuts: ShortcutStore
    /// The module switcher's settings (spec QS-13); nil before the switcher is set up.
    var switcher: SwitcherSettings?

    /// The row being dragged to a new place (spec M-3, SD-4).
    @State private var dragged: FeatureID?
    /// The rows opened with ›, kept for the next time the settings open (spec SD-19).
    @AppStorage("settings.openModules") private var openRaw = ""

    private var openRows: Set<String> { Set(openRaw.split(separator: ",").map(String.init)) }

    private func isOpen(_ feature: FeatureID) -> Binding<Bool> {
        Binding(get: { openRows.contains(feature.rawValue) }, set: { open in
            var rows = openRows
            if open { rows.insert(feature.rawValue) } else { rows.remove(feature.rawValue) }
            openRaw = rows.sorted().joined(separator: ",")
        })
    }

    var body: some View {
        Form {
            Section {
                // Batteries and AI Usage are always tabs of System and AI: not listed (spec MG-9).
                ForEach(settings.featureOrder.filter { $0.mergeHost == nil }, id: \.self) { feature in
                    FeatureRow(feature: feature, settings: settings, shortcuts: shortcuts, isOpen: isOpen(feature)) { musicOptions }
                        .reorderable(feature, in: settings.featureOrder, dragged: $dragged, id: feature.rawValue) {
                            settings.moveFeatures(from: $0, to: $1)
                        }
                }
            } header: {
                HStack {
                    Text("Modules")
                    Spacer()
                    if !openRows.isEmpty {
                        Button("Collapse all") { withAnimation(Motion.quick) { openRaw = "" } }
                            .buttonStyle(.borderless)
                            .font(.caption)
                            .help("Close every module's options")
                    }
                }
            } footer: {
                Text("Drag a row to reorder. At least one module must stay on. › shows a module's shortcut and options: "
                    + "\"Menu bar\" also adds an icon to the menu bar. "
                    + "A module hidden from the modules still runs and opens with its shortcut or the swipe-up row. "
                    + "Batteries is a tab of System, AI Usage a tab of AI. "
                    + "A shortcut opens the module; pressing it again closes it. \"Pin\" keeps it open when opened that way.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section {
                LabeledContent {
                    ShortcutRecorder(shortcut: shortcuts.pinShortcut) { shortcuts.setPinShortcut($0) }
                } label: {
                    SettingsRowLabel(title: "Pin the notch open / release it") {
                        Image(systemName: "lock.fill").foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Pin")
            }
            if let switcher { ModuleSwitcherSections(settings: switcher, modules: settings) }
            ModuleStripSection(settings: settings)
        }
        .formStyle(.grouped)
    }

    /// The cover beside the notch (spec MU-8).
    @ViewBuilder private var musicOptions: some View {
        Toggle("Cover beside the notch", isOn: $settings.showsNowPlaying)
            .disabled(!settings.isEnabled(.music))
            .help("Show what Spotify plays beside the closed notch; hovering it opens Music")
    }

}

/// One module: on or off, its shortcut beside the name; › opens its options (spec SD-5).
private struct FeatureRow<Music: View>: View {
    let feature: FeatureID
    @Bindable var settings: AppSettings
    var shortcuts: ShortcutStore
    @Binding var isOpen: Bool
    @ViewBuilder let musicOptions: () -> Music

    private var isOn: Bool { settings.isSwitchedOn(feature) }
    @State private var pending: KeyShortcut?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                DragHandle()
                SettingsRowLabel(title: feature.title, detail: shortcutSummary) {
                    Image(systemName: feature.symbolName).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                // Left of the switch, so the switches stay in one column (spec M-19, M-23).
                listedButton
                Toggle(feature.title, isOn: Binding(get: { isOn }, set: { settings.setEnabled(feature, $0) }))
                    .labelsHidden()
                    .toggleStyle(.switch)
                Button {
                    withAnimation(Motion.quick) { isOpen.toggle() }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .rotationEffect(.degrees(isOpen ? 90 : 0))
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .help("Shortcut and options for \(feature.title)")
                .accessibilityLabel("Shortcut and options for \(feature.title)")
            }
            if isOpen { options }
            // The Home's tiles, the full settings width (spec HT-20, HT-30).
            if isOpen, feature == .home { HomeTilesEditor(tiles: .shared, order: settings.featureOrder) }
        }
        .revealWhenOpened(isOpen)
    }

    /// The modules sharing this one's shortcut, in press order (spec SC-5).
    private var chain: [FeatureID] {
        shortcuts.shortcuts[feature].map(shortcuts.chain(for:)) ?? []
    }

    /// "⌃Space · 2nd" for a module in a chain (spec SC-8).
    private var shortcutSummary: String? {
        guard let display = shortcuts.shortcuts[feature]?.display else { return nil }
        guard chain.count > 1, let index = chain.firstIndex(of: feature) else { return display }
        return "\(display) · \(KeyShortcut.ordinal(index + 1))"
    }

    /// Where the module stands in its chain (spec SC-8).
    private var pressMenu: some View {
        Picker("Press", selection: Binding(
            get: { chain.firstIndex(of: feature) ?? 0 }, set: { shortcuts.move(feature, toPress: $0) }
        )) {
            ForEach(chain.indices, id: \.self) { Text(KeyShortcut.ordinal($0 + 1)).tag($0) }
        }
        .labelsHidden()
        .fixedSize()
        .help("Which press of the shortcut opens \(feature.title) while the modifiers are held")
    }

    /// A new combination another module uses waits for Replace or Add (spec SC-8).
    private func recorded(_ shortcut: KeyShortcut?) {
        pending = nil
        guard let shortcut else { return shortcuts.set(nil, for: feature) }
        if let current = shortcuts.shortcuts[feature], ShortcutStore.same(current, shortcut) { return }
        if shortcuts.owners(of: shortcut, besides: feature).isEmpty {
            shortcuts.set(shortcut, for: feature)
        } else {
            pending = shortcut
        }
    }

    private func conflict(_ shortcut: KeyShortcut) -> some View {
        let owners = shortcuts.owners(of: shortcut, besides: feature)
        return VStack(alignment: .leading, spacing: 6) {
            Text("\(shortcut.display) is used by \(owners.map(\.title).joined(separator: ", "))")
                .font(.notch(size: 11))
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                Button("Replace") {
                    shortcuts.set(shortcut, for: feature)
                    pending = nil
                }
                Button("Add as \(KeyShortcut.ordinal(owners.count + 1)) press") {
                    shortcuts.set(shortcut, for: feature, adding: true)
                    pending = nil
                }
                Button("Cancel") { pending = nil }
            }
            .controlSize(.small)
        }
    }

    /// The eye: among the modules or not, one click away (spec M-18, M-23).
    private var listedButton: some View {
        let listed = settings.isListed(feature)
        return Button {
            settings.setListed(feature, !listed)
        } label: {
            Image(systemName: listed ? "eye" : "eye.slash")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(width: 20, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(!isOn)
        .opacity(isOn ? 1 : 0.4)
        .help(listed ? "Among the modules; click to hide it (it still opens with its shortcut or the swipe-up row)"
            : "Not among the modules: opens with its shortcut or the swipe-up row; click to show it")
        .accessibilityLabel(listed ? "Hide \(feature.title) from the modules" : "Show \(feature.title) among the modules")
    }

    private var options: some View {
        // A little more room between the option rows (spec M-19).
        VStack(alignment: .leading, spacing: 10) {
            LabeledContent("Shortcut") {
                HStack(spacing: 6) {
                    if chain.count > 1 { pressMenu }
                    ShortcutRecorder(shortcut: shortcuts.shortcuts[feature]) { recorded($0) }
                }
            }
            .disabled(!isOn)
            if let pending { conflict(pending) }
            // Without a shortcut there is nothing to pin: shown unticked (spec SC-2).
            Toggle("Pin when opened with the shortcut", isOn: Binding(
                get: { shortcuts.pinsWhenOpened(feature) }, set: { shortcuts.setPins(feature, $0) }
            ))
            .disabled(!isOn || shortcuts.shortcuts[feature] == nil)
            // Hidden: still runs, opens with its shortcut or the swipe-up row (spec M-18).
            Toggle("Among the modules", isOn: Binding(
                get: { settings.isListed(feature) }, set: { settings.setListed(feature, $0) }
            ))
            .disabled(!isOn)
            .help("Show \(feature.title) in the top row, the strip and the swipes; off: it opens with its shortcut or the swipe-up row")
            if AppSettings.menuBarFeatures.contains(feature) {
                Toggle("Menu bar icon", isOn: Binding(
                    get: { settings.showsInMenuBar(feature) }, set: { settings.setShowsInMenuBar(feature, $0) }
                ))
                .disabled(!isOn)
            }
            if feature == .music { musicOptions() }
        }
        .font(.callout)
        .padding(.leading, 34)
    }
}

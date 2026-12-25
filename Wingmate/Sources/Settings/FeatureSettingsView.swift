import SwiftUI
import UniformTypeIdentifiers

/// Which modules are on, their order, menu bar icons and shortcuts, the module strip and the module
/// switcher (spec M-3, M-7, SC-1, SC-2, SC-10, QS-13, QS-14).
struct FeatureSettingsView: View {
    @Bindable var settings: AppSettings
    var shortcuts: ShortcutStore
    /// The module switcher's settings (spec QS-13); nil before the switcher is set up.
    var switcher: SwitcherSettings?
    /// The modules' pop-ups, in their options (spec E-48).
    var alerts: NotificationPreferences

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
                    FeatureRow(
                        feature: feature, settings: settings, shortcuts: shortcuts, alerts: alerts, isOpen: isOpen(feature),
                        inSwipeRow: switcher.map { $0.moduleSwitcherOn && $0.moduleRow.contains(feature) } ?? false
                    )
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
                    + "Batteries and Screen Time are tabs of System, AI Usage and Claude Code sessions tabs of AI, "
                    + "Weather a tab of Calendar. "
                    + "A shortcut opens the module; pressing it again closes it. The lock (\"Pin\") keeps it open when opened "
                    + "with its shortcut or the swipe-up row.")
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
            CheckboxHelperSection()
            QuickShortcutsSection(shortcuts: shortcuts, settings: settings)
            if let switcher { ModuleSwitcherSections(settings: switcher, modules: settings) }
            ModuleStripSection(settings: settings)
            SwipeDirectionsSection(settings: settings)
        }
        .formStyle(.grouped)
    }
}

/// One module: on or off, its shortcut beside the name; › opens its options (spec SD-5).
/// The tour's Full setup shows it without the handle and the › (spec OB-40).
struct FeatureRow: View {
    let feature: FeatureID
    @Bindable var settings: AppSettings
    var shortcuts: ShortcutStore
    var alerts: NotificationPreferences
    @Binding var isOpen: Bool
    /// In the swipe-up row: it can be pinned without a shortcut (spec SC-17).
    var inSwipeRow = false
    /// In the Modules list: dragged by its handle, opened with ›.
    var inList = true

    private var isOn: Bool { settings.isSwitchedOn(feature) }
    @State private var pending: KeyShortcut?
    /// Calculator › Auto-sum blocks (spec SZ-25).
    @AppStorage(CalculatorSheet.autoSumKey) private var autoSum = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if inList { DragHandle() }
                SettingsRowLabel(title: feature.title, detail: shortcuts.shortcuts[feature]?.display) {
                    Image(symbol: feature.symbolName).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                // Left of the switch, so the switches stay in one column (spec M-19, M-23).
                pinButton
                listedButton
                Toggle(feature.title, isOn: Binding(get: { isOn }, set: { settings.setEnabled(feature, $0) }))
                    .labelsHidden()
                    .toggleStyle(.switch)
                if inList { chevron }
            }
            if isOpen { options }
            // The Home's tiles, the full settings width (spec HT-20, HT-30).
            if isOpen, feature == .home { HomeTilesEditor(tiles: .shared, order: settings.featureOrder) }
        }
        .revealWhenOpened(isOpen)
    }

    private var chevron: some View {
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

    /// A combination something else uses waits for Replace (spec SC-8).
    private func recorded(_ shortcut: KeyShortcut?) {
        pending = nil
        guard let shortcut else { return shortcuts.set(nil, for: feature) }
        if let current = shortcuts.shortcuts[feature], ShortcutStore.same(current, shortcut) { return }
        if shortcuts.users(of: shortcut, besides: feature).isEmpty {
            shortcuts.set(shortcut, for: feature)
        } else {
            pending = shortcut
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

    /// Opened with its shortcut or the swipe-up row it can be pinned open (spec SC-2, SC-17).
    private var canPin: Bool { isOn && (shortcuts.hasShortcut(feature) || inSwipeRow) }
    private var pins: Bool { canPin && shortcuts.pins(feature) }

    /// The lock: pinned when opened, one click away like the eye (spec SC-17).
    private var pinButton: some View {
        Button {
            shortcuts.setPins(feature, !pins)
        } label: {
            Image(systemName: pins ? "lock.fill" : "lock.open")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(width: 20, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(!canPin)
        .opacity(canPin ? 1 : 0.4)
        .help(canPin ? (pins ? "Stays open when opened with its shortcut or the swipe-up row; click to release"
            : "Click to keep it open when opened with its shortcut or the swipe-up row")
            : "Give it a shortcut or put it in the swipe-up row to pin it")
        .accessibilityLabel(pins ? "Don't pin \(feature.title) open" : "Pin \(feature.title) open")
    }

    /// The cover beside the notch (spec MU-8).
    @ViewBuilder private var musicOptions: some View {
        Toggle("Cover beside the notch", isOn: $settings.showsNowPlaying)
            .disabled(!settings.isEnabled(.music))
            .help("Show what plays beside the closed notch; hovering it opens Music")
        MusicPlayerOptions()
            .disabled(!settings.isEnabled(.music))
    }

    private var options: some View {
        // A little more room between the option rows (spec M-19).
        VStack(alignment: .leading, spacing: 10) {
            LabeledContent("Shortcut") {
                ShortcutRecorder(shortcut: shortcuts.shortcuts[feature]) { recorded($0) }
            }
            .disabled(!isOn)
            if let pending {
                ShortcutConflict(shortcut: pending, users: shortcuts.users(of: pending, besides: feature)) {
                    shortcuts.set(pending, for: feature)
                    self.pending = nil
                } cancel: {
                    self.pending = nil
                }
            }
            // Without a shortcut or the swipe-up row there is nothing to pin: shown unticked (spec SC-2, SC-12, SC-17).
            Toggle("Pin when opened with the shortcut or swipe-up", isOn: Binding(
                get: { pins }, set: { shortcuts.setPins(feature, $0) }
            ))
            .disabled(!canPin)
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
            if feature == .music { musicOptions }
            // The module's pop-ups, the same setting as Settings › Notifications (spec E-48).
            ForEach(WingmateAlert.allCases.filter { $0.belongs(to: feature) }, id: \.self) { alert in
                AlertLevelPicker(alert: alert, preferences: alerts)
            }
            if feature == .terminal { TerminalCommandsEditor(store: .shared).disabled(!isOn) }
            if feature == .calculator {
                Toggle("Auto-sum blocks", isOn: $autoSum)
                    .disabled(!isOn)
                    .help("Lines in a row get their sum (Σ) on the empty line below them")
                CurrencyRatesRow(service: .shared)
            }
        }
        .font(.callout)
        .padding(.leading, 34)
    }
}

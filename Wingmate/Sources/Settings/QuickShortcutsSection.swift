import SwiftUI

/// Settings › Modules › Quick shortcuts: one combination (⌃Space) stepping through the ticked
/// modules while its modifiers are held, beside the modules' own shortcuts (spec SC-10…SC-13).
struct QuickShortcutsSection: View {
    var shortcuts: ShortcutStore
    var settings: AppSettings

    /// The row being dragged to a new place (spec SC-11, SD-4).
    @State private var dragged: FeatureID?
    /// A combination something else uses, waiting for Replace (spec SC-13).
    @State private var pending: KeyShortcut?
    /// Turning on while something else uses the combination waits for Replace (spec SC-13).
    @State private var pendingOn = false

    /// The modules that are on, without the always-merged tabs (spec SC-11, MG-9).
    private var available: [FeatureID] {
        settings.featureOrder.filter { $0.mergeHost == nil && settings.isSwitchedOn($0) }
    }

    /// The ticked ones first in press order, then the rest in the modules' order (spec SC-11).
    private var rows: [FeatureID] {
        let modules = available
        let ticked = shortcuts.quickModules.filter { modules.contains($0) }
        return ticked + modules.filter { !ticked.contains($0) }
    }

    /// The ticked modules that take part, in press order.
    private var chain: [FeatureID] {
        let modules = available
        return shortcuts.quickModules.filter { modules.contains($0) }
    }

    var body: some View {
        Section {
            Toggle("Quick shortcuts", isOn: Binding(get: { shortcuts.quickIsOn }, set: { switched($0) }))
            if pendingOn {
                ShortcutConflict(shortcut: shortcuts.quickShortcut, users: others(of: shortcuts.quickShortcut)) {
                    shortcuts.setQuickOn(true)
                    pendingOn = false
                } cancel: {
                    pendingOn = false
                }
            }
            LabeledContent("Shortcut") {
                ShortcutRecorder(shortcut: shortcuts.quickShortcut) { recorded($0) }
            }
            .disabled(!shortcuts.quickIsOn)
            if let pending {
                ShortcutConflict(shortcut: pending, users: others(of: pending)) {
                    shortcuts.setQuickShortcut(pending)
                    self.pending = nil
                } cancel: {
                    self.pending = nil
                }
            }
            if shortcuts.quickIsOn, shortcuts.quickIsTaken {
                Text("\(shortcuts.quickShortcut.display) is taken by macOS or another app; choose another combination.")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            ForEach(rows, id: \.self) { feature in
                row(feature)
                    .reorderable(feature, in: rows, dragged: $dragged, id: feature.rawValue) { from, destination in
                        var moved = rows
                        moved.move(fromOffsets: from, toOffset: destination)
                        let ticked = Set(shortcuts.quickModules)
                        // Modules that are off keep their place at the end (spec SC-11).
                        let hidden = shortcuts.quickModules.filter { !moved.contains($0) }
                        shortcuts.quickModules = moved.filter { ticked.contains($0) } + hidden
                    }
            }
            .disabled(!shortcuts.quickIsOn)
        } header: {
            Text("Quick shortcuts")
        } footer: {
            Text("Hold the modifiers and press the shortcut again to step through the ticked modules; let go to open the chosen one, "
                + "Esc cancels. Drag a row to set which press chooses it. Works beside the modules' own shortcuts.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func row(_ feature: FeatureID) -> some View {
        let press = chain.firstIndex(of: feature)
        return HStack(spacing: 8) {
            DragHandle()
            Toggle(isOn: Binding(get: { shortcuts.quickModules.contains(feature) }, set: { isIn in
                withAnimation(Motion.quick) { shortcuts.setQuick(feature, isIn) }
            })) {
                Label(feature.title, systemImage: feature.symbolName)
            }
            Spacer(minLength: 0)
            if let press {
                Text(KeyShortcut.ordinal(press + 1))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .help("Press \(KeyShortcut.ordinal(press + 1)) chooses \(feature.title)")
            }
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }

    /// Modules and the pin key using the combination; Quick shortcuts itself does not count.
    private func others(of shortcut: KeyShortcut) -> [String] {
        shortcuts.users(of: shortcut, countingQuick: false)
    }

    private func switched(_ isOn: Bool) {
        pendingOn = false
        if isOn, !others(of: shortcuts.quickShortcut).isEmpty {
            pendingOn = true
        } else {
            shortcuts.setQuickOn(isOn)
        }
    }

    /// Delete puts ⌃Space back: the combination is never empty (spec SC-10).
    private func recorded(_ shortcut: KeyShortcut?) {
        pending = nil
        let shortcut = shortcut ?? .controlSpace
        if ShortcutStore.same(shortcut, shortcuts.quickShortcut) { return }
        if others(of: shortcut).isEmpty {
            shortcuts.setQuickShortcut(shortcut)
        } else {
            pending = shortcut
        }
    }
}

/// "⌃Space is used by Notes" with Replace and Cancel (spec SC-8, SC-13).
struct ShortcutConflict: View {
    let shortcut: KeyShortcut
    let users: [String]
    let replace: () -> Void
    let cancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(shortcut.display) is used by \(users.joined(separator: ", "))")
                .font(.notch(size: 11))
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                Button("Replace", action: replace)
                Button("Cancel", action: cancel)
            }
            .controlSize(.small)
        }
    }
}

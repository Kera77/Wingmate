import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Settings › General › Backup: export, import and restore the settings (spec BI-1…BI-8).
struct BackupSettingsSection: View {
    @AppStorage("settingsBackup.includeNotes") private var includeNotes = false
    @State private var message: String?
    @State private var hasBackup = SettingsBackup.latestBackup != nil
    private let lastImport = UserDefaults.standard.string(forKey: SettingsBackup.lastImportKey)

    var body: some View {
        Section {
            Toggle("Include notes and personal lists", isOn: $includeNotes)
            HStack {
                Button("Export Settings…", action: export)
                Button("Import Settings…", action: importFile)
                Button("Restore previous settings", action: restore)
                    .disabled(!hasBackup)
            }
            if let message {
                Text(message).font(.caption).foregroundStyle(.secondary)
            }
        } header: {
            Text("Backup")
        } footer: {
            Text(footer).font(.caption).foregroundStyle(.secondary)
        }
    }

    private var footer: String {
        var text = "Sign-ins, keys, AI chats, clipboard history, tray files, mail accounts, the weather's place and saved Terminal "
            + "commands are never in the file. "
            + "Include notes and personal lists adds the Notes draft and what names your apps, sites, calendars, lists, places, "
            + "automations and AI templates: keep such a file to yourself. "
            + "Permissions are not imported: grant them again in Settings › Permissions."
        if let lastImport { text += "\nLast import: \(lastImport)." }
        return text
    }

    private func export() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Wingmate Settings \(Date().formatted(.iso8601.year().month().day())).json"
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try SettingsBackup.export(to: url, includeNotes: includeNotes)
            message = "Saved to \(url.lastPathComponent)."
        } catch {
            message = "Couldn't save it: \(error.localizedDescription)"
        }
    }

    private func importFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard confirm(
            "Import these settings?",
            "Replaces your current settings. A backup of the current ones is saved first. Wingmate restarts to apply them.",
            button: "Import"
        ) else { return }
        do {
            _ = try SettingsBackup.stageImport(from: url)
            SettingsBackup.relaunch()
        } catch {
            message = error.localizedDescription
        }
    }

    private func restore() {
        guard confirm(
            "Restore the previous settings?", "Brings back the settings from before the last import. Wingmate restarts.", button: "Restore"
        ) else { return }
        do {
            try SettingsBackup.stageRestore()
            SettingsBackup.relaunch()
        } catch {
            message = error.localizedDescription
            hasBackup = SettingsBackup.latestBackup != nil
        }
    }

    private func confirm(_ title: String, _ text: String, button: String) -> Bool {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        alert.addButton(withTitle: button)
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }
}

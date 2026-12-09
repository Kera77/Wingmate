import AppKit
import SwiftUI

/// Settings › Switcher › Window snapping (spec WS-1…WS-4).
struct WindowSnapSettingsSection: View {
    @Bindable var settings = WindowSnapSettings.shared

    var body: some View {
        Section {
            Toggle("Window snapping", isOn: $settings.isOn)
            if settings.isOn {
                Toggle("Snap by dragging to screen edges", isOn: $settings.snapsAtEdges)
                SettingsSlider(title: "Gap", value: $settings.gap, range: 0...20, step: 1) { "\(Int($0)) pt" }
            }
        } header: {
            Text("Window snapping")
        } footer: {
            Text("Drag a window by its title to the left or right edge for half the screen, to a corner for a quarter, to the "
                + "top to fill it. Dragged away, it gets its earlier size back. Needs Accessibility.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        if settings.isOn {
            Section("Snapping shortcuts") {
                ForEach(SnapAction.allCases) { action in
                    LabeledContent(action.title) {
                        ShortcutRecorder(shortcut: settings.shortcuts[action]) { settings.shortcuts[action] = $0 }
                    }
                }
            }
            Section("Not snapped in these apps") {
                ForEach(settings.excludedApps, id: \.self) { identifier in
                    HStack {
                        Text(NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier)
                            .map { FileManager.default.displayName(atPath: $0.path) } ?? identifier)
                        Spacer()
                        Button("Remove") { settings.setExcluded(identifier, false) }.buttonStyle(.link)
                    }
                }
                Button("Add App…", action: addExcluded)
            }
        }
    }

    private func addExcluded() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        NSApp.activate()
        guard panel.runModal() == .OK, let url = panel.url, let identifier = Bundle(url: url)?.bundleIdentifier else { return }
        settings.setExcluded(identifier, true)
    }
}

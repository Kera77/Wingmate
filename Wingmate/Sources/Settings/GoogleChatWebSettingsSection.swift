import SwiftUI

/// Settings › Chats › Google Chat: read the web app, how often, and what it sees (spec GW-14).
struct GoogleChatWebSettingsSection: View {
    @Bindable var chatWeb: GoogleChatWebService
    @State private var installed = GoogleChatAppDownload.installedVersion
    @State private var latest: GoogleChatAppDownload.Release?
    @State private var download = "Check for the newest version"
    @State private var isBusy = false

    var body: some View {
        Section {
            appRow
            Toggle("Read from the Google Chat web app", isOn: $chatWeb.isEnabled)
            if chatWeb.isEnabled {
                LabeledContent("Check every") {
                    HStack(spacing: 6) {
                        Text("\(chatWeb.interval) s").monospacedDigit()
                        Stepper("", value: $chatWeb.interval, in: GoogleChatWebService.intervalRange, step: 5).labelsHidden()
                    }
                }
                LabeledContent("Status") {
                    Text(status).foregroundStyle(chatWeb.state == .reading ? .green : .secondary)
                }
            }
        } header: {
            Text("Google Chat")
        } footer: {
            Text("Reads the Google Chat web app added to the Dock from Safari, through Accessibility only: "
                + "a chat read there leaves the notch, and replies go straight into it. Nothing is sent anywhere else, "
                + "and messages are kept in memory only. Without it, notifications and typing are used.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// The native app's version and a Download / Update button (spec GW-46).
    private var appRow: some View {
        LabeledContent("Google Chat app") {
            HStack(spacing: 8) {
                Text(download).foregroundStyle(.secondary)
                Button(buttonTitle) { Task { await downloadNewest() } }
                    .disabled(isBusy || (latest != nil && !canUpdate))
            }
        }
        .task { await checkNewest() }
    }

    private var canUpdate: Bool {
        guard let latest else { return true }
        return installed.map { UpdateLogic.isNewer(latest.version, than: $0) } ?? true
    }

    private var buttonTitle: String {
        installed == nil ? "Download" : (canUpdate ? "Update" : "Up to Date")
    }

    private func checkNewest() async {
        installed = GoogleChatAppDownload.installedVersion
        latest = try? await GoogleChatAppDownload.latest()
        let have = installed.map { "Installed \($0)" } ?? "Not installed"
        download = latest.map { "\(have) · newest \($0.version)" } ?? have
    }

    private func downloadNewest() async {
        isBusy = true
        defer { isBusy = false }
        download = "Downloading…"
        do {
            let release: GoogleChatAppDownload.Release
            if let latest { release = latest } else { release = try await GoogleChatAppDownload.latest() }
            try await GoogleChatAppDownload.install(release)
            await checkNewest()
        } catch {
            download = (error as? UpdateInstaller.Failure)?.message ?? "Download failed: \(error.localizedDescription)"
        }
    }

    private var status: String {
        switch chatWeb.state {
        case .off: "Off"
        case .noAccess: "Needs Accessibility access"
        case .notRunning: "The Google Chat web app isn't running"
        case .notRecognized: "Not readable: the page wasn't recognized"
        case .reading:
            "Reading · \(chatWeb.snapshot?.unreadTotal ?? 0) unread"
                + (chatWeb.snapshot?.hasHome == true
                    ? " · with message text"
                    : " · no message text: open the web app's Home and keep its window out of the Dock")
        }
    }
}

import AppKit
import SwiftUI

/// Settings › General › AI: the services shown, the default service, and only the chosen service's settings
/// (spec AI-9, AI-42, AI-46).
struct AISettingsSection: View {
    @Bindable var chat: ClaudeChatService

    var body: some View {
        Section {
            // Which services the AI module offers (spec AI-42).
            LabeledContent("Services in the AI module") {
                HStack {
                    ForEach(AIProvider.allCases, id: \.self) { provider in
                        Toggle(provider.title, isOn: Binding(
                            get: { !chat.hiddenProviders.contains(provider) }, set: { chat.setShown(provider, $0) }
                        ))
                        .toggleStyle(.checkbox)
                    }
                }
            }
            Picker("Default service", selection: $chat.provider) {
                ForEach(chat.shownProviders, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            providerSettings(chat.provider)
        } header: {
            Text("AI")
        } footer: {
            Text(footer(chat.provider) + " ⌃⌥A asks from anywhere.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .onAppear { GeminiCLI.refreshModels() }
    }

    /// Only the chosen service's settings (spec AI-46).
    @ViewBuilder
    private func providerSettings(_ provider: AIProvider) -> some View {
        if provider != .apple {
            Picker("\(provider.title) model", selection: Binding(
                get: { chat.model(for: provider) ?? "" },
                set: { chat.setDefaultModel($0.isEmpty ? nil : $0, for: provider) }
            )) {
                Text("Default").tag("")
                ForEach(provider.models()) { Text($0.title).tag($0.id) }
            }
        }
        switch provider {
        case .chatgpt:
            Picker("ChatGPT answers", selection: Binding(get: { chat.chatGPTMode }, set: { chat.chatGPTMode = $0 })) {
                ForEach(ChatGPTMode.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            LabeledContent("ChatGPT account") {
                Button("Sign in to ChatGPT…", action: chat.signInToChatGPT)
                    .disabled(CodexCLI.locate() == nil)
            }
        case .gemini:
            // The Antigravity app does not ship agy, so a missing CLI gets an install link (spec AI-45).
            LabeledContent("Gemini account") {
                if GeminiCLI.locate() == nil {
                    Button("Install Antigravity CLI…") { NSWorkspace.shared.open(GeminiCLI.installPage) }
                } else {
                    Button("Sign in to Gemini…", action: GeminiCLI.signIn)
                }
            }
        case .claude:
            // Which account answers, once there are several (spec AI-53).
            if chat.claudeAccounts.count > 1 {
                Picker("Claude account", selection: Binding(
                    get: { chat.claudeAccount.id },
                    set: { id in chat.claudeAccounts.first { $0.id == id }.map { chat.claudeAccount = $0 } }
                )) {
                    ForEach(chat.claudeAccounts) { Text($0.name).tag($0.id) }
                }
            }
        case .apple:
            EmptyView()
        }
    }

    private func footer(_ provider: AIProvider) -> String {
        switch provider {
        case .claude:
            "Claude runs through Claude Code, with the account this Mac is signed in with, or with one added under AI usage "
                + "accounts. New models appear by themselves."
        case .chatgpt:
            "ChatGPT runs through Codex in the ChatGPT app, with the account this Mac is signed in with. Codex answers "
                + "in the notch (sign in once with the button, or open Codex in the ChatGPT app); with a free account "
                + "without Codex choose ChatGPT, which opens chatgpt.com."
        case .gemini:
            GeminiCLI.locate() == nil
                ? GeminiCLI.missing
                : "Gemini runs through Google's Antigravity CLI (agy), with the Google account it is signed in with."
        case .apple:
            "Apple runs on this Mac, offline (macOS 26 and Apple Intelligence)."
        }
    }
}

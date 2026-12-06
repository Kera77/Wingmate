import SwiftUI

/// Usage like Claude's own usage screen (spec CL-3).
struct ClaudeUsageView: View {
    var service: ClaudeUsageService
    let isActive: Bool

    static var blue: Color { Theme.blue }

    /// Claude, ChatGPT or Gemini (spec AI-6, AI-49).
    @AppStorage("usageProvider") private var provider = AIProvider.claude.rawValue

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                CapsulePicker(
                    items: AIProvider.metered,
                    selection: Binding(get: { AIProvider(rawValue: provider) ?? .claude }, set: { item in
                        provider = item.rawValue
                        if item != .claude { service.refresh(item) }
                    }),
                    title: \.title
                )
                Spacer()
                headerControls
                MergedTabsPicker()
            }
            Group {
                if provider == AIProvider.chatgpt.rawValue {
                    chatGPT
                } else if provider == AIProvider.gemini.rawValue {
                    gemini
                } else {
                    claude
                }
            }
            .tabContent(provider)
        }
    }

    /// Updated, "Show at notch" and refresh, for Claude and ChatGPT alike (spec AI-6b).
    private var headerControls: some View {
        // Each AI has its own pin: the one whose tab is open (spec CL-20, AI-49).
        let shownAI = AIProvider(rawValue: provider) ?? .claude
        let updated = switch shownAI {
        case .chatgpt: service.gptUpdated
        case .gemini: service.gemUpdated
        default: service.lastUpdated
        }
        let pinned = service.isPinned(shownAI)
        return HStack(spacing: 8) {
            if let updated {
                Text("Updated \(updated.formatted(date: .omitted, time: .shortened))")
                    .font(.notch(size: 10))
                    .foregroundStyle(Color.white.level(0.35))
            }
            Button { service.togglePinned(shownAI) } label: {
                Label(pinned ? "At notch" : "Show at notch", systemImage: pinned ? "pin.fill" : "pin")
                    .font(.notch(size: 10, weight: .semibold))
                    .foregroundStyle(pinned ? Color.white : Color.white.level(0.6))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.white.level(pinned ? 0.2 : 0.08)))
            }
            .buttonStyle(.notch)
            .notchHover(.capsule)
            .help("Keep \(shownAI.title)'s usage next to the notch, also below 70%")
            .accessibilityLabel("Keep \(shownAI.title)'s usage next to the notch")
            Button {
                service.refresh(shownAI)
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.notch(size: 11, weight: .semibold))
                    .foregroundStyle(Color.white.level(0.6))
            }
            .buttonStyle(.notch)
            .help("Refresh")
            .accessibilityLabel("Refresh")
        }
    }

    private var chatGPT: some View {
        Group {
            if service.gptLimits.isEmpty {
                message("ChatGPT's limits appear after Codex was used once (in the AI module, the Codex app or ChatGPT).")
            } else {
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(service.gptLimits) { UsageRow(limit: $0) }
                    }
                }
                .scrollIndicators(.never)
            }
        }
        .onAppear { service.refreshChatGPT() }
    }

    /// Gemini's limits from the Antigravity CLI (spec AI-49).
    private var gemini: some View {
        Group {
            if service.gemLimits.isEmpty {
                message(GeminiCLI.locate() == nil ? GeminiCLI.missing
                    : "Gemini's limits appear once the Antigravity CLI (agy) is signed in.")
            } else {
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(service.gemLimits) { UsageRow(limit: $0) }
                    }
                }
                .scrollIndicators(.never)
            }
        }
        .onAppear { service.refreshGemini() }
    }

    private var claude: some View {
        VStack(alignment: .leading, spacing: 8) {
            if service.hasSeveralAccounts { accountRow }
            claudeContent
                .tabContent(service.selection ?? Self.auto)
        }
    }

    /// Auto or an account picked by hand, and the account shown (spec CL-11, CL-12).
    private var accountRow: some View {
        HStack(spacing: 8) {
            CapsulePicker(items: accountItems, selection: accountSelection, title: accountTitle)
            Spacer(minLength: 4)
            HStack(spacing: 5) {
                if service.isConsuming(service.shownID) {
                    Circle().fill(Color.green).frame(width: 6, height: 6)
                        .help("In use: its session is growing")
                }
                Text(service.shownAccount.name)
                    .font(.notch(size: 11, weight: .semibold))
                    .foregroundStyle(Color.white.level(0.7))
                    .lineLimit(1)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Showing \(service.shownAccount.name)")
        }
    }

    private static let auto = "auto"

    private var accountItems: [String] {
        [Self.auto] + service.accounts.map(\.id)
    }

    private var accountSelection: Binding<String> {
        let service = service
        return Binding<String>(
            get: { service.selection ?? Self.auto },
            set: { (id: String) in service.select(id == Self.auto ? nil : id) }
        )
    }

    private func accountTitle(_ id: String) -> String {
        if id == Self.auto { return "Auto" }
        let account: ClaudeAccount? = service.accounts.first { $0.id == id }
        return account?.name ?? id
    }

    private var claudeContent: some View {
        Group {
            switch service.state {
            case .loaded:
                list
            case .idle, .loading:
                message("Loading usage…", showsProgress: true)
            case .noCredentials:
                message("No Claude Code login found, or keychain access was denied.\n"
                    + "Sign in to Claude Code, then refresh.", showsRetry: true)
            case .signedOut where !service.shownAccount.isClaudeCode:
                VStack(spacing: 10) {
                    message("\(service.shownAccount.name) is signed out.")
                    Button("Sign in again") { service.signIn(replacing: service.shownID) }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                }
            case .signedOut:
                // Renewing Claude Code's login was refused (spec CL-19).
                VStack(spacing: 10) {
                    message("Claude Code is signed out. Sign in here to keep seeing your usage, "
                        + "or type /login in Claude Code, then refresh.")
                    HStack(spacing: 8) {
                        Button("Sign in") { service.signIn() }
                            .buttonStyle(.borderedProminent)
                            .disabled(service.isSigningIn)
                        Button("Refresh", action: service.refresh)
                            .buttonStyle(.bordered)
                    }
                    .controlSize(.small)
                }
            case .failed(let error):
                message("Couldn't load usage: \(error)", showsRetry: true)
            }
        }
        .onAppear { if isActive { service.refreshIfStale() } }
        .onChange(of: isActive) { _, active in
            if active { service.refreshIfStale() }
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(service.limits) { UsageRow(limit: $0) }
                }
            }
            .scrollIndicators(.never)
        }
    }

    private func message(_ text: String, showsProgress: Bool = false, showsRetry: Bool = false) -> some View {
        VStack(spacing: 10) {
            if showsProgress { ProgressView().controlSize(.small) }
            Text(text)
                .font(.notch(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if showsRetry {
                Button("Refresh", action: service.refresh)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct UsageRow: View {
    let limit: UsageLimit

    private var color: Color { UsageLevelStyle.color(limit.level, normal: ClaudeUsageView.blue) }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(limit.title)
                    .font(.notch(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                Spacer()
                Text("\(Int(limit.utilization.rounded()))%")
                    .font(.notch(size: 14, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(limit.level == .normal ? Color.white : color)
                    .usageWarning(limit.level)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.level(0.15))
                    Capsule()
                        .fill(color)
                        .frame(width: proxy.size.width * limit.utilization / 100)
                }
            }
            .frame(height: 6)
            if let reset = limit.resetsAt {
                Text("Resets \(UsageAlerts.resetText(reset, now: Date()))")
                    .font(.notch(size: 11))
                    .foregroundStyle(Color.white.level(0.45))
            }
        }
    }
}

/// Claude usage in the notch.
struct ClaudeUsageFeatureView: View {
    var service: ClaudeUsageService
    let isActive: Bool

    var body: some View {
        ClaudeUsageView(service: service, isActive: isActive)
            .padding(.top, 6)
    }
}

/// Content of the Claude usage menu bar panel.
struct ClaudeUsageMenuBarView: View {
    var service: ClaudeUsageService
    var state: MenuBarPanelState

    var body: some View {
        ClaudeUsageView(service: service, isActive: true)
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 14)
            .popoverChrome(arrowX: state.arrowX)
    }
}

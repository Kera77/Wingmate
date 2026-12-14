import SwiftUI

/// Claude Code's sessions, newest activity on top, as the AI module's Sessions tab (spec CS-1…CS-4).
struct ClaudeSessionsView: View {
    var service: ClaudeSessionService
    /// Brings the session's app (and project window) forward and closes the notch (spec CS-2).
    let open: (ClaudeSession) -> Void

    @State private var hooksInstalled = ClaudeQuestionHook.isInstalled()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("Claude Code sessions")
                    .font(.notch(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                Spacer()
                if service.hasFinished {
                    Button("Clear finished") { withAnimation(.snappy) { service.clearFinished() } }
                        .buttonStyle(.notch)
                        .font(.notch(size: 11))
                        .foregroundStyle(Color.white.level(0.6))
                }
                MergedTabsPicker()
            }
            if service.withDeploys().isEmpty && OtherAgentService.shared.sessions.isEmpty {
                empty
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(service.withDeploys()) { session in
                            ClaudeSessionRow(session: session)
                                .onTapGesture { open(session) }
                                .contextMenu {
                                    if let deploy = session.deploy {
                                        Button("Dismiss deploy") { service.dismissDeploy(deploy.project) }
                                    }
                                    if session.deploy == nil || !session.id.hasPrefix("deploy:") {
                                        Button("Remove") { service.remove(session.id) }
                                    }
                                }
                        }
                        OtherAgentRows()
                    }
                }
                .scrollIndicators(.never)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Which files each session has changed (spec U-33).
        .task { await AgentFiles.shared.watch() }
    }

    private var empty: some View {
        VStack(spacing: 6) {
            Image(systemName: "terminal")
                .font(.notch(size: 22))
                .foregroundStyle(Color.white.level(0.4))
            Text("No Claude Code sessions yet")
                .font(.notch(size: 13, weight: .semibold))
                .foregroundStyle(.white)
            Text(hooksInstalled
                ? "They show up here as soon as one starts in Terminal, VS Code or the Claude app."
                : "Wingmate learns about sessions through Claude Code's hooks.")
                .font(.notch(size: 11))
                .foregroundStyle(Color.white.level(0.55))
                .multilineTextAlignment(.center)
            if !hooksInstalled {
                Button {
                    try? ClaudeQuestionHook.setInstalled(true)
                    hooksInstalled = ClaudeQuestionHook.isInstalled()
                } label: {
                    Text("Turn on")
                        .font(.notch(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Theme.blue))
                        .contentShape(Capsule())
                }
                .buttonStyle(.notch)
                .notchHover(.capsule)
            }
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct ClaudeSessionRow: View {
    let session: ClaudeSession
    /// The deploy's steps opened with the arrow (spec CS-19).
    @State private var showsSteps = false

    var body: some View {
        HStack(spacing: 10) {
            icon
                .frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(session.project)
                        .font(.notch(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .layoutPriority(1)
                    if let name = session.name {
                        // The session's own name, as in the "Claude finished" row (spec CS-15).
                        Text(name)
                            .font(.notch(size: 12))
                            .foregroundStyle(Color.white.level(0.75))
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    ClaudeSessionStateCapsule(state: session.state, deploy: session.deployPhase, awaitsDeploy: session.awaitsDeploy)
                        .fixedSize()
                    Spacer(minLength: 4)
                    TimelineView(.everyMinute) { context in
                        Text(Self.elapsed(since: session.since, now: context.date))
                            .font(.notch(size: 11))
                            .monospacedDigit()
                            .foregroundStyle(Color.white.level(0.5))
                    }
                }
                if let deploy = session.deploy {
                    HStack(spacing: 4) {
                        DeploySummaryLine(deploy: deploy)
                        Spacer(minLength: 4)
                        Button {
                            withAnimation(.snappy) { showsSteps.toggle() }
                        } label: {
                            Image(systemName: showsSteps ? "chevron.up" : "chevron.down")
                                .font(.notch(size: 10, weight: .semibold))
                                .foregroundStyle(Color.white.level(0.6))
                                .frame(width: 18, height: 14)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.notch)
                        .help(showsSteps ? "Hide the deploy's steps" : "Show the deploy's steps")
                    }
                    if showsSteps {
                        DeployStepList(deploy: deploy)
                            .padding(.top, 2)
                    }
                } else if let detail = session.detail {
                    Text(detail)
                        .font(.notch(size: 11))
                        .foregroundStyle(Color.white.level(0.5))
                        .lineLimit(1)
                }
                if let files = AgentFiles.shared.entries[session.id] { AgentFilesLine(entry: files) }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.fill))
        .contentShape(Rectangle())
    }

    @ViewBuilder private var icon: some View {
        if let app = session.app, let image = BadgeIconCache.appIcon(bundleID: app) {
            Image(nsImage: image).resizable().scaledToFit()
        } else {
            Image(systemName: "terminal")
                .font(.notch(size: 14))
                .foregroundStyle(Color.white.level(0.6))
        }
    }

    /// "now", "12 min", "2 h 5 min".
    static func elapsed(since: Date, now: Date) -> String {
        let minutes = max(0, Int(now.timeIntervalSince(since) / 60))
        if minutes < 1 { return "now" }
        if minutes < 60 { return "\(minutes) min" }
        let rest = minutes % 60
        return rest == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(rest) min"
    }
}

struct ClaudeSessionStateCapsule: View {
    let state: ClaudeSession.State
    /// A deploy's phase stands in for the state (spec CS-18, CS-21, CS-22).
    var deploy: DeployProgress.Phase?
    /// In place of the title: a deploy's step beside the ring (spec CS-27).
    var text: String?
    /// Done, but not deployed yet: a white box instead of the tick (spec CS-34).
    var awaitsDeploy = false

    private var notDeployed: Bool { awaitsDeploy && deploy == nil && [.ready, .finished].contains(state) }

    var body: some View {
        HStack(spacing: 3) {
            if let deploy {
                deployMark(deploy)
            } else if notDeployed {
                Image(systemName: "shippingbox").font(.notch(size: 8, weight: .bold))
            } else {
                stateMark
            }
            Text(text ?? deploy?.title ?? (notDeployed ? ClaudeSession.notDeployedTitle : state.title))
                .font(.notch(size: 10, weight: .semibold))
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .foregroundStyle(deploy?.color ?? color)
        .background(Capsule().fill((deploy?.color ?? color).opacity(0.18)))
        .fixedSize()
    }

    @ViewBuilder private func deployMark(_ phase: DeployProgress.Phase) -> some View {
        switch phase {
        case .deploying:
            Image(systemName: "ellipsis").font(.notch(size: 9, weight: .bold))
                .symbolEffect(.variableColor.iterative, options: .repeating)
        case .deployed:
            Image(systemName: "checkmark").font(.notch(size: 8, weight: .bold))
        case .failed:
            Image(systemName: "xmark").font(.notch(size: 8, weight: .bold))
        case .stalled:
            EmptyView()
        }
    }

    @ViewBuilder private var stateMark: some View {
            switch state {
            case .finished:
                Image(systemName: "checkmark").font(.notch(size: 8, weight: .bold))
            case .working:
                Image(systemName: "ellipsis").font(.notch(size: 9, weight: .bold))
                    .symbolEffect(.variableColor.iterative, options: .repeating)
            default:
                EmptyView()
            }
    }

    private var color: Color { notDeployed ? .white : Self.color(state) }

    static func color(_ state: ClaudeSession.State) -> Color {
        switch state {
        case .working, .asks, .needsYou: .orange
        case .finished: .green
        case .ready, .background: Color.white.level(0.6)
        }
    }
}

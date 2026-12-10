import AppKit
import SwiftUI

/// The Terminal module: the tabs above, the shown shell below, filling the module (spec TE-1…TE-6).
struct TerminalFeatureView: View {
    var store: TerminalStore
    let isActive: Bool
    /// The AI module is on: a failure can be explained (spec TE-17).
    var canExplain = false
    var explain: (String) -> Void = { _ in }
    /// A split tab takes the large panel (spec TE-18).
    var relayout: () -> Void = {}
    /// Settings › Modules with the Terminal's options open (spec TE-14).
    var editCommands: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            header
            if let session = store.selected {
                HStack(spacing: 6) {
                    pane(session)
                    if let partner = store.partners[session.id] {
                        pane(partner).transition(.opacity)
                    }
                }
            } else {
                Spacer(minLength: 0)
            }
        }
        .padding(.top, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // The shell starts when the module shows, and again after the last one exited (spec TE-3, TE-16).
        .task(id: isActive) {
            store.isVisible = isActive
            if isActive { store.start() }
        }
        .onChange(of: store.isSplit) { relayout() }
        .animation(NotchController.animation, value: store.isSplit)
    }

    private func pane(_ session: TerminalSession) -> some View {
        let split = store.isSplit
        let focused = !split || store.focused?.id == session.id
        return TerminalHost(session: session, store: store, isActive: isActive, isFocused: focused)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            // The panel that types, when there are two (spec TE-18).
            .overlay {
                if split {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.white.level(focused ? 0.35 : 0.08), lineWidth: 1)
                        .allowsHitTesting(false)
                }
            }
    }

    /// The panel's last command failed, the AI can explain it (spec TE-17).
    @ViewBuilder private var explainButton: some View {
        if canExplain, let run = store.focusedRun, run.failed {
            Button { explain(run.explainPrompt) } label: {
                Label("Explain error", systemImage: "sparkles").font(.notch(size: 11, weight: .semibold))
            }
            .buttonStyle(.notch)
            .foregroundStyle(Theme.blue)
            .help("Ask the AI why “\(run.command.prefix(40))” failed; sends the command and its last output")
        }
    }

    /// The saved commands (spec TE-14).
    private var commandsMenu: some View {
        Menu {
            ForEach(store.commands.filter { !$0.command.isEmpty }) { command in
                Button(command.title) { store.run(command) }
            }
            if store.commands.contains(where: { !$0.command.isEmpty }) { Divider() }
            Button("Edit Commands…", action: editCommands)
        } label: {
            Image(systemName: "bolt.fill").font(.notch(size: 11, weight: .semibold))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Saved commands")
        .accessibilityLabel("Saved commands")
    }

    private func iconButton(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.notch(size: 12, weight: .semibold))
        }
        .buttonStyle(.notch)
        .help(help)
        .accessibilityLabel(help)
    }

    private var header: some View {
        HStack(spacing: 6) {
            // Titles follow the program in front and the folder (spec TE-4).
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                ScrollView(.horizontal) {
                    HStack(spacing: 4) {
                        ForEach(store.sessions) { session in
                            TerminalTab(
                                title: session.title, isSelected: session.id == store.selected?.id,
                                select: { store.selectedID = session.id }, close: { store.close(session) }
                            )
                        }
                    }
                }
                .scrollIndicators(.never)
            }
            Button {
                store.newSession()
            } label: {
                Image(systemName: "plus").font(.notch(size: 11, weight: .semibold))
            }
            .buttonStyle(.notch)
            .disabled(store.sessions.count >= TerminalStore.maxTabs)
            .help("New tab (⌘T)")
            Spacer(minLength: 4)
            explainButton
            iconButton("doc.on.doc", help: "Copy the last command's output") { store.copyLastOutput() }
                .disabled(store.focusedRun == nil)
            commandsMenu
            iconButton("sparkle", help: "Claude Code in this folder, in a new tab") { store.startClaude() }
                .disabled(store.sessions.count >= TerminalStore.maxTabs)
            iconButton(
                store.isSplit ? "rectangle" : "rectangle.split.2x1", help: store.isSplit ? "Close the second panel (⌘D)" : "Split (⌘D)"
            ) {
                store.toggleSplit()
            }
            iconButton("arrow.up.forward.app", help: "Open this folder in Terminal", action: openInTerminal)
        }
        .foregroundStyle(Color.white.level(0.85))
        .frame(height: 22)
    }

    /// Terminal opens in the shown tab's folder, else in the home folder (spec TE-6).
    private func openInTerminal() {
        let folder = store.focused?.directory ?? NSHomeDirectory()
        let terminal = URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app")
        NSWorkspace.shared.open([URL(fileURLWithPath: folder, isDirectory: true)], withApplicationAt: terminal,
                                configuration: NSWorkspace.OpenConfiguration())
    }
}

/// One tab's capsule: its title and an × to close it.
private struct TerminalTab: View {
    let title: String
    let isSelected: Bool
    let select: () -> Void
    let close: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.notch(size: 11, weight: .semibold))
                .lineLimit(1)
                .frame(maxWidth: 120)
            Button(action: close) {
                Image(systemName: "xmark").font(.notch(size: 8, weight: .bold))
            }
            .buttonStyle(.notch)
            .help("Close tab (⌘W)")
            .accessibilityLabel("Close \(title)")
        }
        .foregroundStyle(isSelected ? Color.white : Color.white.level(0.6))
        .padding(.horizontal, 9)
        .frame(height: 22)
        .background(Capsule(style: .continuous).fill(isSelected ? Color.white.level(0.22) : Color.white.level(0.08)))
        .contentShape(Capsule())
        .onTapGesture(perform: select)
    }
}

/// Puts the shown tab's terminal view into the panel and gives it the keyboard while the module is active.
private struct TerminalHost: NSViewRepresentable {
    let session: TerminalSession
    let store: TerminalStore
    let isActive: Bool
    /// The panel that gets the keyboard (spec TE-18).
    var isFocused = true

    func makeNSView(context: Context) -> TerminalContainerView {
        let container = TerminalContainerView(frame: .zero)
        container.store = store
        return container
    }

    func updateNSView(_ container: TerminalContainerView, context: Context) {
        container.store = store
        container.setActive(isActive && isFocused)
        // Every display's panel has this page: only the one showing the module takes the view.
        guard isActive else { return }
        container.show(session.view)
        // The panel becomes key a moment after it opens.
        if isFocused { DispatchQueue.main.async { container.takeFocus() } }
    }
}

/// The Terminal module's wings (spec PV-9): the shown tab left, how many are open right.
enum TerminalWing {
    static func tabs(_ count: Int) -> String {
        count == 0 ? "No shell running" : "\(count) tab\(count == 1 ? "" : "s")"
    }
}

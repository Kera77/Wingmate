import AppKit
import Observation
import SwiftTerm

/// The Terminal module's shells. They live on while the notch is closed, switches modules or
/// moves to another display (spec TE-1…TE-4). Nothing typed or shown is logged (spec TE-8).
@MainActor
@Observable
final class TerminalStore {
    static let shared = TerminalStore()

    static let maxTabs = 8
    static let fontSizes: ClosedRange<CGFloat> = 9...24
    static let defaultFontSize: CGFloat = 12

    private(set) var sessions: [TerminalSession] = []
    var selectedID: UUID?
    /// A split tab's second panel, by the tab's id (spec TE-18).
    private(set) var partners: [UUID: TerminalSession] = [:]
    /// The panel that types: the tab or its partner (spec TE-18).
    private(set) var focusedID: UUID?
    /// Each panel's last finished command (spec TE-15, TE-17).
    private(set) var runs: [UUID: TerminalRun] = [:]
    /// Saved commands of the lightning menu (spec TE-14).
    var commands: [TerminalCommand] {
        didSet { TerminalCommand.save(commands, to: defaults) }
    }
    /// The module is in sight: no "done" notice then (spec TE-13).
    /// shortcut: one flag for every display's panel; fine while one display shows the module at a time.
    var isVisible = false
    /// Where the "done" notices go (spec TE-13).
    @ObservationIgnored var notices: NoticeService?
    @ObservationIgnored private var restored = false
    private(set) var fontSize: CGFloat {
        didSet { defaults.set(Double(fontSize), forKey: Self.fontKey) }
    }

    private static let fontKey = "terminalFontSize"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored = (defaults.object(forKey: Self.fontKey) as? Double).map { CGFloat($0) } ?? Self.defaultFontSize
        fontSize = min(max(stored, Self.fontSizes.lowerBound), Self.fontSizes.upperBound)
        commands = TerminalCommand.load(from: defaults)
        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.saveTabs() }
        }
    }

    var selected: TerminalSession? {
        sessions.first { $0.id == selectedID } ?? sessions.last
    }

    /// The panel that types: the selected tab, or its second panel (spec TE-18).
    var focused: TerminalSession? {
        guard let selected else { return nil }
        if let partner = partners[selected.id], partner.id == focusedID { return partner }
        return selected
    }

    /// The panel in use, started when there is none (spec TE-3).
    func current() -> TerminalSession? {
        start()
        return focused
    }

    var isSplit: Bool { selected.map { partners[$0.id] != nil } ?? false }

    /// The shown module's shells: last launch's tabs the first time, else a new one (spec TE-3, TE-16).
    func start() {
        guard selected == nil else { return }
        if !restored {
            restored = true
            if restoreTabs() { return }
        }
        newSession()
    }

    @discardableResult
    func newSession(in directory: String? = nil) -> TerminalSession? {
        guard sessions.count < Self.maxTabs else { return nil }
        let session = makeSession(in: directory)
        sessions.append(session)
        selectedID = session.id
        focusedID = session.id
        DiagnosticsLog.append("terminal", "tab started (\(sessions.count) open)")
        return session
    }

    private func makeSession(in directory: String?) -> TerminalSession {
        let session = TerminalSession(fontSize: fontSize, directory: directory) { [weak self] session, code in
            self?.ended(session, exitCode: code)
        }
        let id = session.id
        session.view.onFocus = { [weak self] in self?.focusedID = id }
        session.onRun = { [weak self] session, run in self?.finished(run, in: session) }
        return session
    }

    func close(_ session: TerminalSession) {
        session.terminate()
        remove(session)
    }

    /// ⌘W: the panel in use; the tab when it is not split (spec TE-18).
    func closeFocused() {
        if let focused { close(focused) }
    }

    /// ⌘D: a second shell beside the tab's, in its folder; again: the second one closes (spec TE-18).
    func toggleSplit() {
        guard let selected else { return }
        if let partner = partners[selected.id] {
            close(partner)
            return
        }
        let partner = makeSession(in: selected.directory)
        partners[selected.id] = partner
        focusedID = partner.id
        DiagnosticsLog.append("terminal", "split")
    }

    /// Runs a line in the panel in use; a new tab when a program is in front there (spec TE-14).
    func run(_ line: String) {
        guard let target = focused.flatMap({ $0.isIdle ? $0 : nil }) ?? newSession() else { return }
        target.run(line)
    }

    /// A saved command, in its folder when it has one (spec TE-14).
    func run(_ command: TerminalCommand) {
        run(command.line)
        DiagnosticsLog.append("terminal", "saved command run")
    }

    /// A new tab in the panel's folder running Claude Code (spec TE-18).
    func startClaude() {
        guard let session = newSession(in: focused?.directory) else { return }
        session.run("claude")
        DiagnosticsLog.append("terminal", "claude started")
    }

    var focusedRun: TerminalRun? { focused.flatMap { runs[$0.id] } }

    /// The last output to the clipboard (spec TE-15).
    func copyLastOutput() {
        guard let output = focusedRun?.output else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(output, forType: .string)
    }

    /// ⌘1…⌘9 picks a tab.
    func select(index: Int) {
        guard sessions.indices.contains(index) else { return }
        selectedID = sessions[index].id
        focusedID = selectedID
    }

    /// ⌘⇧[ and ⌘⇧] step through the tabs.
    func step(by offset: Int) {
        guard let selected, let index = sessions.firstIndex(where: { $0.id == selected.id }), !sessions.isEmpty else { return }
        select(index: (index + offset + sessions.count) % sessions.count)
    }

    /// ⌘+ ⌘− change the size, ⌘0 (nil) resets it (spec TE-2).
    func setFontSize(_ size: CGFloat?) {
        let next = min(max(size ?? Self.defaultFontSize, Self.fontSizes.lowerBound), Self.fontSizes.upperBound)
        guard next != fontSize else { return }
        fontSize = next
        sessions.forEach { $0.setFontSize(next) }
    }

    private func ended(_ session: TerminalSession, exitCode: Int32?) {
        DiagnosticsLog.append("terminal", "tab ended, exit \(exitCode.map(String.init) ?? "signal")")
        remove(session)
    }

    /// A second panel goes alone; a split tab's own shell leaves the second one as the tab (spec TE-18).
    private func remove(_ session: TerminalSession) {
        runs[session.id] = nil
        if let tab = partners.first(where: { $0.value.id == session.id })?.key {
            partners[tab] = nil
            focusedID = tab
            return
        }
        guard let index = sessions.firstIndex(where: { $0.id == session.id }) else { return }
        if let partner = partners.removeValue(forKey: session.id) {
            sessions[index] = partner
            if selectedID == session.id { selectedID = partner.id }
            focusedID = partner.id
            return
        }
        sessions.remove(at: index)
        if selectedID == session.id {
            selectedID = sessions.isEmpty ? nil : sessions[min(index, sessions.count - 1)].id
            focusedID = selectedID
        }
    }

    // MARK: - Finished commands (spec TE-13)

    static let noticeAfter: TimeInterval = 10

    private func finished(_ run: TerminalRun, in session: TerminalSession) {
        runs[session.id] = run
        guard !isVisible, run.duration >= Self.noticeAfter else { return }
        let tab = partners.first { $0.value.id == session.id }?.key ?? session.id
        selectedID = tab
        focusedID = session.id
        let code = run.exitCode.map(String.init) ?? "?"
        notices?.show(StickyNotice(
            title: run.failed ? "Command failed · exit \(code)" : "Command finished",
            detail: String(run.command.prefix(60)) + " · " + ClockText.duration(run.duration),
            date: Date(), symbol: run.failed ? "xmark.circle.fill" : "checkmark.circle.fill", sourceName: "Terminal",
            opens: .terminal, stays: 60, alert: .terminalDone
        ))
    }

    // MARK: - Tabs kept across launches (spec TE-16)

    private static let tabsKey = "terminalTabs"
    private static let selectedKey = "terminalSelectedTab"

    private func saveTabs() {
        let tabs = sessions.map { tab in [tab.directory, partners[tab.id]?.directory].compactMap { $0 } }
        defaults.set(tabs.filter { !$0.isEmpty }, forKey: Self.tabsKey)
        defaults.set(sessions.firstIndex { $0.id == selected?.id } ?? 0, forKey: Self.selectedKey)
    }

    private func restoreTabs() -> Bool {
        let tabs = (defaults.array(forKey: Self.tabsKey) as? [[String]] ?? []).prefix(Self.maxTabs)
        defaults.removeObject(forKey: Self.tabsKey)
        guard !tabs.isEmpty else { return false }
        for folders in tabs {
            guard let tab = newSession(in: folders.first) else { break }
            if folders.count > 1 { partners[tab.id] = makeSession(in: folders[1]) }
        }
        select(index: min(defaults.integer(forKey: Self.selectedKey), sessions.count - 1))
        focusedID = selectedID
        DiagnosticsLog.append("terminal", "\(sessions.count) tabs restored")
        return true
    }
}

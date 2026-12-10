import AppKit
import Observation

/// Follows the Google Chat web app (Safari, added to the Dock) through Accessibility: which
/// conversations are unread, and replies typed straight into its message box (spec GW-1…GW-15).
@MainActor
@Observable
final class GoogleChatWebService {
    enum State: Equatable {
        case off
        case noAccess
        case notRunning
        case notRecognized
        case reading
    }

    /// The web app can't be used for this: reply the old way (spec GW-9).
    struct Unavailable: Error {}

    struct Failure: Error, CustomStringConvertible {
        let description: String
    }

    private(set) var state: State = .off
    private(set) var snapshot: ChatWebSnapshot?
    /// When each conversation was last seen unread (spec GW-7).
    @ObservationIgnored private(set) var lastSeenUnread: [String: Date] = [:]
    /// Until when Google may mark the reader's open conversation read (spec GW-40, GW-43).
    @ObservationIgnored var readAllowedUntil = Date.distantPast
    /// Conversations the reader opened without Google marking them read: back on Home they look
    /// read there until it reloads, so they stay unread as last seen meanwhile (spec GW-44).
    @ObservationIgnored var heldOpen: [String: Date] = [:]

    var isEnabled: Bool {
        didSet { defaults.set(isEnabled, forKey: "googleChatWebEnabled"); restart() }
    }

    /// Seconds between two reads (spec GW-6).
    var interval: Int {
        didSet { defaults.set(interval, forKey: "googleChatWebInterval"); restart() }
    }

    static let intervalRange = 5...30

    /// The conversation list beside the conversation; hidden: the unread ones as cards (spec GW-42).
    var showsChatList: Bool {
        didSet { defaults.set(showsChatList, forKey: "googleChatShowsChatList") }
    }

    /// Read from the native app's invisible reader window: nothing moves in sight, and nothing
    /// is marked read but by a reply or the tick (spec GW-39, GW-40).
    var usesReader: Bool { state == .reading && snapshot?.fromReader == true }

    /// Called with every new snapshot.
    @ObservationIgnored var onSnapshot: ((ChatWebSnapshot) -> Void)?
    /// A reply sent in the background did not show up in Google Chat (spec GW-31).
    @ObservationIgnored var onReplyProblem: ((String) -> Void)?
    /// Checks the last reply arrived, then goes back to Home (spec GW-30, GW-31).
    @ObservationIgnored var replyConfirmation: Task<Void, Never>?
    /// The conversation opened only to read it, until the web app is back on Home (spec GW-36).
    @ObservationIgnored var openedToRead: String?
    @ObservationIgnored var homeTask: Task<Void, Never>?

    private let defaults: UserDefaults
    @ObservationIgnored private var timer: Poller?
    @ObservationIgnored private var isReading = false
    @ObservationIgnored private(set) var windowTokenHint: UInt64?
    @ObservationIgnored private var lastLoggedState: State?
    /// The last read of the reader window: kept while it reloads (spec GW-40).
    @ObservationIgnored private var lastReaderRead: Date?

    init(defaults: UserDefaults) {
        self.defaults = defaults
        isEnabled = defaults.object(forKey: "googleChatWebEnabled") as? Bool ?? true
        let stored = defaults.object(forKey: "googleChatWebInterval") as? Int ?? 10
        interval = min(max(stored, Self.intervalRange.lowerBound), Self.intervalRange.upperBound)
        showsChatList = defaults.object(forKey: "googleChatShowsChatList") as? Bool ?? true
    }

    func start() { restart() }

    func stop() {
        timer?.invalidate()
        timer = nil
        snapshot = nil
        state = .off
    }

    private func restart() {
        timer?.invalidate()
        timer = nil
        guard isEnabled else { return stop() }
        timer = Poller.start(
            every: TimeInterval(interval), isActive: { [weak self] in self?.isEnabled ?? false }, action: { [weak self] in self?.refresh() }
        )
        refresh()
    }

    /// The Google Chat web app, if it runs.
    nonisolated static func webAppPID() -> pid_t? {
        webApp()?.processIdentifier
    }

    /// The web app's identifier as Notification Center records it (lower case).
    nonisolated static func webAppIdentifier() -> String? {
        webApp()?.bundleIdentifier?.lowercased()
    }

    /// The native app wins over the Safari web app when both run (spec GW-38).
    nonisolated private static func webApp() -> NSRunningApplication? {
        let chats = NSWorkspace.shared.runningApplications.filter { isChatApp(bundleID: $0.bundleIdentifier, name: $0.localizedName) }
        return chats.first { $0.bundleIdentifier?.lowercased() == WebNotificationSource.googleChatApp } ?? chats.first
    }

    /// The native Google Chat app, or a Safari web app named Chat (spec GW-38).
    nonisolated static func isChatApp(bundleID: String?, name: String?) -> Bool {
        let identifier = (bundleID ?? "").lowercased()
        return identifier == WebNotificationSource.googleChatApp
            || (identifier.hasPrefix("com.apple.safari.webapp") && (name ?? "").localizedCaseInsensitiveContains("chat"))
    }

    /// Reads the web app now (also on every Google Chat notification, spec GW-6).
    func refresh() {
        guard isEnabled, !isReading else { return }
        guard AXIsProcessTrusted() else { return setState(.noAccess) }
        guard let pid = Self.webAppPID() else {
            snapshot = nil
            return setState(.notRunning)
        }
        isReading = true
        let hint = windowTokenHint
        Task {
            let result = await Task.detached { GoogleChatWebReader.snapshot(pid: pid, windowToken: hint) }.value
            isReading = false
            apply(result)
        }
    }

    private func apply(_ result: (ChatWebSnapshot, UInt64?)?) {
        guard isEnabled else { return }
        guard let (found, token) = result else {
            // The reader window reloads after held reads: its last read stands meanwhile (spec GW-40).
            if snapshot?.fromReader == true, let last = lastReaderRead, Date().timeIntervalSince(last) < 20 { return }
            snapshot = nil
            return setState(.notRecognized)
        }
        windowTokenHint = token
        let now = Date()
        heldOpen = Self.stillHeld(heldOpen, in: found, now: now)
        let read = now < readAllowedUntil ? found : Self.keepingOpenUnread(found, previous: snapshot, held: Set(heldOpen.keys))
        lastReaderRead = read.fromReader ? now : nil
        if read.fromReader != snapshot?.fromReader {
            DiagnosticsLog.write("google-chat-web", read.fromReader ? "reading the reader window" : "reading the app's windows")
        }
        for conversation in read.conversations where conversation.isUnread { lastSeenUnread[conversation.id] = now }
        snapshot = read
        setState(.reading)
        onSnapshot?(read)
    }

    /// Open in the reader window, a conversation looks read though nothing was marked read: it
    /// stays unread as last seen until Google may mark it (spec GW-43).
    /// Also the ones opened earlier whose read Google was not told yet (spec GW-44).
    nonisolated static func keepingOpenUnread(
        _ read: ChatWebSnapshot, previous: ChatWebSnapshot?, held: Set<String> = []
    ) -> ChatWebSnapshot {
        guard read.fromReader else { return read }
        var kept = read
        for (index, now) in read.conversations.enumerated() where !now.isUnread && (now.key == read.openID || held.contains(now.key)) {
            guard let before = previous?.conversations.first(where: { $0.key == now.key && $0.isUnread }) else { continue }
            kept.conversations[index] = ChatWebConversation(
                id: now.id, name: now.name.isEmpty ? before.name : now.name, isUnread: true,
                unreadCount: before.unreadCount, preview: now.preview ?? before.preview
            )
        }
        return kept
    }

    /// A held conversation is let go once the reader shows it unread on its own (it reloaded),
    /// or after a minute: read since in the app the owner sees, it may go (spec GW-44).
    nonisolated static func stillHeld(_ held: [String: Date], in read: ChatWebSnapshot, now: Date) -> [String: Date] {
        held.filter { key, since in
            now.timeIntervalSince(since) < 60
                && !read.conversations.contains { $0.key == key && $0.isUnread && read.openID != key }
        }
    }

    private func setState(_ new: State) {
        state = new
        guard new != lastLoggedState else { return }
        lastLoggedState = new
        // The state only, never names or messages (spec GW-12, GW-13).
        DiagnosticsLog.write("google-chat-web", "state: \(new)")
    }

    // MARK: - Conversations

    /// The sidebar conversation a notification title names ("Sender (Space)" → the space), or
    /// nil when none or more than one fits.
    func conversation(forTitle title: String) -> ChatWebConversation? {
        guard let snapshot else { return nil }
        return Self.match(title, in: snapshot.conversations)
    }

    nonisolated static func match(_ title: String, in conversations: [ChatWebConversation]) -> ChatWebConversation? {
        let wanted = GoogleChatJump.conversationName(from: title)
        let fold: (String) -> String = {
            $0.trimmingCharacters(in: .whitespaces).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        }
        let exact = conversations.filter { fold($0.name) == fold(wanted) }
        if exact.count == 1 { return exact[0] }
        guard exact.isEmpty else { return nil }
        let loose = conversations.filter { GoogleChatJump.matches(wanted, in: [$0.name]) }
        return loose.count == 1 ? loose[0] : nil
    }

    /// The chat or group a notification belongs to, also when it comes from a followed thread
    /// whose title is the thread's or names the chat among other words (spec GW-33): the matched
    /// conversation's name; nil when the title already names one (it stays as it is, sender and
    /// all), else the longest known conversation name the title contains.
    nonisolated static func chatName(forTitle title: String, in conversations: [ChatWebConversation]) -> String? {
        guard match(title, in: conversations) == nil else { return nil }
        let fold: (String) -> String = {
            $0.trimmingCharacters(in: .whitespaces).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        }
        let folded = fold(title)
        return conversations
            .filter { $0.name.count >= 3 && folded.contains(fold($0.name)) }
            .max { $0.name.count < $1.name.count }?
            .name
    }

    /// Opens the conversation in the background and gives its messages once the page shows
    /// them, not the previous conversation's (spec GW-17); nil when it did not open in time.
    func openAndRead(conversationID id: String) async -> [ChatWebMessage]? {
        guard state == .reading, let pid = Self.webAppPID() else { return nil }
        let hint = windowTokenHint
        let key = ChatWebConversation(id: id, name: "", isUnread: true).key
        // The last background read is enough to compare with: no extra walk of the page (spec GW-20b).
        let before = snapshot
        let wasOpen = before?.openID == key
        let reader = usesReader
        // In the reader nothing is marked read: back Home at once, no undoing later (spec GW-41).
        if !reader { noteOpenedToRead(key) }
        if !wasOpen {
            guard await Task.detached(operation: { GoogleChatWebReader.open(id, pid: pid, windowToken: hint) }).value
            else { return nil }
        }
        let old = Set(before?.messages.map(\.id) ?? [])
        let shown = await waitFor(pid, timeout: Self.loadTimeout) { snapshot in
            snapshot.openID == key && !snapshot.messages.isEmpty
                && (wasOpen || Set(snapshot.messages.map(\.id)).isDisjoint(with: old))
        }
        if reader {
            if Date() >= readAllowedUntil { heldOpen[key] = Date() }
            await goHome(pid, after: "read")
        } else {
            refresh()
        }
        return shown.map { Self.withSender($0.messages, of: before?.conversations.first { $0.key == key }) }
    }

    /// No sender heading among the messages read: they all continue the last group, whose sender
    /// the Home list names (spec GW-44).
    nonisolated static func withSender(_ messages: [ChatWebMessage], of conversation: ChatWebConversation?) -> [ChatWebMessage] {
        guard messages.allSatisfy({ $0.sender == nil && !$0.isMine }), let preview = conversation?.preview,
              !preview.isMine, let sender = preview.sender, !sender.isEmpty
        else { return messages }
        return messages.map { ChatWebMessage(id: $0.id, text: $0.text, isMine: false, sender: sender) }
    }

    private static let loadTimeout: Duration = .seconds(6)

    /// Brings the web app forward with the conversation open (spec GW-19).
    /// - Returns: false when the web app is not running.
    @discardableResult
    func openInApp(title: String) -> Bool {
        guard let pid = Self.webAppPID(), let app = NSRunningApplication(processIdentifier: pid) else { return false }
        // Opened to be looked at there: it stays (spec GW-36).
        noteOpenedToRead(nil)
        app.activate()
        guard let conversation = conversation(forTitle: title) else { return true }
        let hint = windowTokenHint
        let id = conversation.id
        Task.detached {
            // The shown window may be on another Space until the app is in front (spec GW-39).
            try? await Task.sleep(for: .milliseconds(300))
            _ = GoogleChatWebReader.open(id, pid: pid, windowToken: hint, shown: true)
        }
        return true
    }

    /// The web app can write into this conversation: it is read and the name is unambiguous (spec GW-18).
    func canWrite(title: String) -> Bool {
        state == .reading && conversation(forTitle: title) != nil
    }

    /// Opens the conversation in the web app, in the background, so it is read there too (spec GW-8).
    /// Not with the reader window: only a reply or the tick marks read there (spec GW-40).
    func markRead(title: String) {
        guard state == .reading, !usesReader, let conversation = conversation(forTitle: title), conversation.isUnread,
              let pid = Self.webAppPID()
        else { return }
        let hint = windowTokenHint
        let id = conversation.id
        noteOpenedToRead(conversation.key)
        Task {
            _ = await Task.detached { GoogleChatWebReader.open(id, pid: pid, windowToken: hint) }.value
            try? await Task.sleep(for: .milliseconds(800))
            refresh()
        }
    }

    /// The tick: read in Google Chat now, through the reader window when there is one (spec GW-34, GW-40).
    func markReadNow(title: String) {
        guard usesReader else { return markRead(title: title) }
        guard let conversation = conversation(forTitle: title), conversation.isUnread else { return }
        markReadInReader(conversation)
    }

    /// Opens the conversation in the reader, lets Google mark it read, and goes back Home (spec GW-40).
    func markReadInReader(_ conversation: ChatWebConversation) {
        guard let pid = Self.webAppPID() else { return }
        let hint = windowTokenHint
        let key = conversation.key
        Task {
            guard await Task.detached(operation: { GoogleChatWebReader.open(conversation.id, pid: pid, windowToken: hint) }).value
            else { return DiagnosticsLog.write("google-chat-web", "mark read: not opened") }
            _ = await waitFor(pid, timeout: .seconds(6)) { $0.openID == key }
            await allowRead(pid, key: key)
            try? await Task.sleep(for: .seconds(1))
            await goHome(pid, after: "mark read")
        }
    }

    /// Lets Google mark the reader's open conversation read (spec GW-40).
    func allowRead(_ pid: pid_t, key: String) async {
        heldOpen[key] = nil
        readAllowedUntil = Date().addingTimeInterval(10)
        let hint = windowTokenHint
        let pressed = await Task.detached { GoogleChatWebReader.allowRead(pid: pid, windowToken: hint) }.value
        DiagnosticsLog.write("google-chat-web", pressed ? "read allowed in the reader" : "reader: allow button not found")
    }
}

import AppKit
import IOKit.pwr_mgt
import Observation

/// How long Keep Awake runs (spec QT-3, KA-3, KA-4).
enum KeepAwakeLength: Hashable, Sendable {
    case minutes(Int)
    case untilTimerEnds
    /// While any AI session works or a deploy runs (spec KA-17, KA-18).
    case untilSessionsEnd
    case indefinitely

    /// The fixed choices of the menu (spec KA-3).
    static let presets: [KeepAwakeLength] = [.minutes(30), .minutes(60), .minutes(120)]
    /// The first click ever (spec KA-2).
    static let firstDefault: KeepAwakeLength = .minutes(60)

    var seconds: TimeInterval? {
        if case .minutes(let minutes) = self { return TimeInterval(minutes * 60) }
        return nil
    }

    var title: String {
        switch self {
        case .minutes(let minutes): Self.title(minutes: minutes)
        case .untilTimerEnds: "Until a timer ends"
        case .untilSessionsEnd: "Until session ends"
        // The Mac never sleeps (spec KA-19).
        case .indefinitely: "Never"
        }
    }

    nonisolated static func title(minutes: Int) -> String {
        let hours = minutes / 60
        let rest = minutes % 60
        if hours == 0 { return "\(minutes) min" }
        if rest == 0 { return hours == 1 ? "1 hour" : "\(hours) hours" }
        return "\(hours) h \(rest) min"
    }

    /// Kept in the defaults: "30", "untilTimer", "indefinitely".
    var stored: String {
        switch self {
        case .minutes(let minutes): String(minutes)
        case .untilTimerEnds: "untilTimer"
        case .untilSessionsEnd: "untilSessions"
        case .indefinitely: "indefinitely"
        }
    }

    init?(stored: String) {
        switch stored {
        case "untilTimer": self = .untilTimerEnds
        case "untilSessions": self = .untilSessionsEnd
        case "indefinitely": self = .indefinitely
        default:
            guard let minutes = Int(stored), (1...Self.maxMinutes).contains(minutes) else { return nil }
            self = .minutes(minutes)
        }
    }

    static let maxMinutes = 24 * 60

    /// A typed custom length (spec KA-4): the timer's rules (TM-7), 1 minute to 24 hours.
    nonisolated static func custom(from text: String) -> KeepAwakeLength? {
        guard let seconds = DurationInput.parse(text), seconds >= 60 else { return nil }
        return .minutes(min(Int((seconds / 60).rounded()), maxMinutes))
    }

    /// What is left, short (spec KA-5): "1:24" from an hour up, "24m" below.
    nonisolated static func remaining(_ seconds: TimeInterval) -> String {
        let minutes = max(1, Int((seconds / 60).rounded(.up)))
        if minutes < 60 { return "\(minutes)m" }
        return String(format: "%d:%02d", minutes / 60, minutes % 60)
    }
}

/// Why Keep Awake stopped (spec KA-9, KA-12).
enum KeepAwakeEnd: Equatable, Sendable {
    case hand
    case expired
    case battery(Int)
    case quit

    /// Turned off by itself: announced (spec KA-9).
    var announcement: String? {
        switch self {
        case .expired: "Keep Awake off"
        case .battery(let level): "Keep Awake off · battery \(level)%"
        case .hand, .quit: nil
        }
    }

    var logName: String {
        switch self {
        case .hand: "by hand"
        case .expired: "expired"
        case .battery(let level): "battery \(level)%"
        case .quit: "quit"
        }
    }
}

/// Keeps the Mac (and the display) awake: one state for the top-row button, the quick toggle
/// tile, the Home tile and the shortcut (spec QT-2, QT-3, KA-1…KA-12).
@MainActor
@Observable
final class KeepAwake {
    static let shared = KeepAwake()

    private(set) var isOn = false
    private(set) var length: KeepAwakeLength?
    private(set) var until: Date?
    /// The last custom length typed, offered again in the menu (spec KA-4).
    private(set) var lastCustom: KeepAwakeLength?

    var untilTimerEnds: Bool { isOn && length == .untilTimerEnds }

    /// Told when it turns itself off, with the HUD line (spec KA-9).
    @ObservationIgnored var onEndedByItself: ((String) -> Void)?

    /// An AI session works or a deploy runs, and when one last did (spec KA-17).
    @ObservationIgnored private var sessionsAtWork: () -> Bool = { false }
    @ObservationIgnored private var lastSessionWork = Date.distantPast

    @ObservationIgnored private var systemAssertion: IOPMAssertionID?
    @ObservationIgnored private var displayAssertion: IOPMAssertionID?
    @ObservationIgnored private var ticker: Timer?
    @ObservationIgnored private var watching = false
    @ObservationIgnored private let defaults: UserDefaults

    private static let lastKey = "keepAwakeLast"
    private static let customKey = "keepAwakeCustom"
    private static let resumeKey = "keepAwakeResume"
    /// The longest gap between two looks at the end and the battery (spec KA-7).
    static let checkInterval: TimeInterval = 15

    var settings: ToolsSettings { .shared }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        lastCustom = defaults.string(forKey: Self.customKey).flatMap(KeepAwakeLength.init(stored:))
    }

    /// What a plain click turns on (spec KA-2).
    var lastLength: KeepAwakeLength {
        defaults.string(forKey: Self.lastKey).flatMap(KeepAwakeLength.init(stored:)) ?? .firstDefault
    }

    /// A click on the button, the tile or the shortcut (spec KA-2).
    func toggle() {
        if isOn { stop(.hand) } else { start(lastLength) }
    }

    func start(_ length: KeepAwakeLength, isCustom: Bool = false) {
        self.length = length
        guard takeAssertions() else {
            self.length = nil
            return
        }
        until = length.seconds.map { Date().addingTimeInterval($0) }
        isOn = true
        lastSessionWork = Date()
        defaults.set(length.stored, forKey: Self.lastKey)
        if isCustom {
            lastCustom = length
            defaults.set(length.stored, forKey: Self.customKey)
        }
        watch()
        DiagnosticsLog.append("tools", "keep awake on: \(length.title)")
        check()
    }

    /// "+30 min" (spec KA-3).
    func extend(minutes: Int) {
        guard isOn, let until else { return }
        let later = max(until, Date()).addingTimeInterval(TimeInterval(minutes * 60))
        self.until = later
        DiagnosticsLog.append("tools", "keep awake extended by \(minutes) min")
    }

    /// Restart beside the notch: the same length, counted from now (spec KA-16).
    func restart(now: Date = Date()) {
        guard isOn, let seconds = length?.seconds else { return }
        until = now.addingTimeInterval(seconds)
        DiagnosticsLog.append("tools", "keep awake restarted: \(length?.title ?? "-")")
    }

    func stop(_ reason: KeepAwakeEnd) {
        guard isOn else { return }
        releaseAssertions()
        ticker?.invalidate()
        ticker = nil
        // An update restarts Wingmate in the middle of a session or of Never: it goes on afterwards (spec KA-17, KA-19).
        if reason == .quit, let length, length == .untilSessionsEnd || length == .indefinitely {
            defaults.set(length.stored, forKey: Self.resumeKey)
        } else {
            defaults.removeObject(forKey: Self.resumeKey)
        }
        isOn = false
        length = nil
        until = nil
        DiagnosticsLog.append("tools", "keep awake off: \(reason.logName)")
        if let line = reason.announcement { onEndedByItself?(line) }
    }

    /// A timer ended: "Until a timer ends" stops (spec QT-3).
    func timerEnded() {
        if untilTimerEnds { stop(.expired) }
    }

    /// "Keep the display awake too" changed: it counts at once (spec KA-6).
    func displaySettingChanged() {
        guard isOn else { return }
        syncDisplayAssertion()
    }

    /// The display's assertion as the setting and the length want it, also when the length changes.
    private func syncDisplayAssertion() {
        if keepsDisplay {
            if displayAssertion == nil { displayAssertion = Self.assertion(kIOPMAssertionTypePreventUserIdleDisplaySleep) }
        } else if let displayAssertion {
            IOPMAssertionRelease(displayAssertion)
            self.displayAssertion = nil
        }
    }

    /// Below the battery limit without the charger (spec KA-8): the level, else nil.
    var batteryBelowLimit: Int? {
        Self.batteryStop(
            enabled: settings.keepAwakeBatteryStop, limit: settings.keepAwakeBatteryLimit,
            onBattery: PowerMonitor.isOnBattery(), level: HUDAnnouncer.batteryLevel()
        )
    }

    /// The end, then the battery (spec KA-7, KA-8).
    func check(now: Date = Date()) {
        guard isOn else { return }
        if let end = Self.end(now: now, until: until, battery: batteryBelowLimit) { return stop(end) }
        guard length == .untilSessionsEnd else { return }
        if sessionsAtWork() { lastSessionWork = now }
        // Also the sessions that send no events, e.g. Codex's or ones older than this launch (spec KA-18).
        Task { [weak self] in
            let working = await Task.detached(priority: .utility) { AISessionLogs.anyAtWork() }.value
            if working { self?.lastSessionWork = Date() }
        }
        if Self.sessionsEnded(lastWork: lastSessionWork, now: now) { stop(.expired) }
    }

    /// What goes on after a restart; `true` is the older way of keeping "until sessions end" (spec KA-17, KA-19).
    nonisolated static func resumed(_ stored: Any?) -> KeepAwakeLength? {
        if let flag = stored as? Bool { return flag ? .untilSessionsEnd : nil }
        guard let text = stored as? String, let length = KeepAwakeLength(stored: text),
              length == .untilSessionsEnd || length == .indefinitely else { return nil }
        return length
    }

    /// Never keeps the display awake too, whatever the setting (spec KA-6, KA-19).
    private var keepsDisplay: Bool { settings.keepAwakeDisplay || length == .indefinitely }

    /// Every session has been done for three minutes: the Mac may sleep (spec KA-17).
    nonisolated static func sessionsEnded(lastWork: Date, now: Date) -> Bool { now.timeIntervalSince(lastWork) >= 180 }

    /// Told at launch which sessions to wait for (spec KA-17).
    func follow(_ sessions: ClaudeSessionService) {
        sessionsAtWork = { sessions.hasUnfinishedWork() }
        if let resumed = Self.resumed(defaults.object(forKey: Self.resumeKey)) { start(resumed) }
        defaults.removeObject(forKey: Self.resumeKey)
    }

    nonisolated static func end(now: Date, until: Date?, battery: Int?) -> KeepAwakeEnd? {
        if let until, now >= until { return .expired }
        if let battery { return .battery(battery) }
        return nil
    }

    nonisolated static func batteryStop(enabled: Bool, limit: Int, onBattery: Bool, level: Int?) -> Int? {
        guard enabled, onBattery, let level, level < limit else { return nil }
        return level
    }

    // MARK: - Assertions (spec KA-6)

    private func takeAssertions() -> Bool {
        if systemAssertion == nil {
            guard let created = Self.assertion(kIOPMAssertionTypePreventUserIdleSystemSleep) else { return false }
            systemAssertion = created
        }
        syncDisplayAssertion()
        return true
    }

    private func releaseAssertions() {
        if let systemAssertion { IOPMAssertionRelease(systemAssertion) }
        if let displayAssertion { IOPMAssertionRelease(displayAssertion) }
        systemAssertion = nil
        displayAssertion = nil
    }

    private static func assertion(_ type: String) -> IOPMAssertionID? {
        var created = IOPMAssertionID(0)
        let result = IOPMAssertionCreateWithName(
            type as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), "Wingmate Keep Awake" as CFString, &created
        )
        return result == kIOReturnSuccess ? created : nil
    }

    // MARK: - Watching the clock, the wake and the power source (spec KA-7, KA-8)

    private func watch() {
        if ticker == nil {
            let timer = Timer(timeInterval: Self.checkInterval, repeats: true) { _ in
                MainActor.assumeIsolated { KeepAwake.shared.check() }
            }
            timer.tolerance = 2
            RunLoop.main.add(timer, forMode: .common)
            ticker = timer
        }
        guard !watching else { return }
        watching = true
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { KeepAwake.shared.check() }
        }
        PowerMonitor.shared.listeners.append { _, _ in KeepAwake.shared.check() }
    }
}

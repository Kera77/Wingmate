import AppKit
import CoreAudio
import os

/// Each app's own volume and output (spec AV-1…AV-4). An app is tapped only while its level is
/// not 100 %, it is muted or it plays elsewhere; otherwise macOS plays it untouched.
@available(macOS 14.2, *)
@MainActor
@Observable
final class AudioMixer {
    static let shared = AudioMixer()

    struct Setting: Codable, Equatable {
        var level = 1.0
        var muted = false
        /// A device UID; nil: the system output.
        var output: String?

        var isUntouched: Bool { level == 1 && !muted && output == nil }
    }

    struct Row: Identifiable, Equatable {
        let id: String
        let name: String
        let isPlaying: Bool
    }

    private(set) var rows: [Row] = []
    private(set) var settings: [String: Setting] {
        didSet { save(settings, key: Self.settingsKey) }
    }
    private(set) var pinned: [String] {
        didSet { UserDefaults.standard.set(pinned, forKey: Self.pinnedKey) }
    }

    @ObservationIgnored private var lastHeard: [String: Date] = [:]
    @ObservationIgnored private var taps: [String: Running] = [:]
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var viewers = 0
    /// The sound clients, the devices and the output at the last look.
    @ObservationIgnored private var lastLists: [AudioObjectID] = []
    /// Tap keys that failed, so a missing permission is not retried every second.
    @ObservationIgnored private var failed: Set<String> = []

    private struct Running {
        let tap: ProcessTap
        let gain: OSAllocatedUnfairLock<Float>
        let key: String
    }

    private static let settingsKey = "mixerSettings"
    private static let pinnedKey = "mixerPinned"
    /// A silent app stays, dimmed, for a minute (spec AV-1).
    private static let lingering: TimeInterval = 60

    private init() {
        let data = UserDefaults.standard.data(forKey: Self.settingsKey) ?? Data()
        settings = (try? JSONDecoder().decode([String: Setting].self, from: data)) ?? [:]
        pinned = UserDefaults.standard.stringArray(forKey: Self.pinnedKey) ?? []
    }

    /// At launch: saved levels come back as soon as their apps play (spec AV-4).
    func start() { reschedule() }

    func appeared() {
        viewers += 1
        refresh()
        reschedule()
    }

    func disappeared() {
        viewers = max(0, viewers - 1)
        reschedule()
    }

    func setting(_ appID: String) -> Setting { settings[appID] ?? Setting() }

    func update(_ appID: String, _ change: (inout Setting) -> Void) {
        var setting = setting(appID)
        change(&setting)
        settings[appID] = setting.isUntouched ? nil : setting
        refresh()
        reschedule()
    }

    func togglePin(_ appID: String) {
        if pinned.contains(appID) { pinned.removeAll { $0 == appID } } else { pinned.insert(appID, at: 0) }
        refresh()
    }

    func resetAll() {
        settings = [:]
        failed = []
        refresh()
        reschedule()
    }

    private func reschedule() {
        let interval: TimeInterval? = viewers > 0 ? 1 : settings.isEmpty ? nil : 3
        timer?.invalidate()
        timer = interval.map { RepeatingTimer.start(every: $0) { [weak self] in self?.look() } }
    }

    /// Unseen, only new sound clients or devices matter: their names are not asked for while the lists are the same (spec RF-23).
    private func look() {
        let system = AudioObjectID(kAudioObjectSystemObject)
        let lists = AudioProperty.objects(system, kAudioHardwarePropertyProcessObjectList)
            + AudioProperty.objects(system, kAudioHardwarePropertyDevices) + [SoundOutputs.current ?? 0]
        guard viewers > 0 || lists != lastLists else { return }
        lastLists = lists
        refresh()
    }

    func refresh() {
        let entries = AudioProcesses.list()
        let apps = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && $0 != .current }
        var playing: [String: Bool] = [:]
        for entry in entries {
            guard let app = Self.owner(of: entry.bundleID, among: apps) else { continue }
            playing[app, default: false] = playing[app, default: false] || entry.isPlaying
        }
        let now = Date()
        for (app, isPlaying) in playing where isPlaying { lastHeard[app] = now }
        applyTaps(entries: entries, running: Set(playing.keys))
        rows = playing.keys.filter { app in
            playing[app] == true || pinned.contains(app) || settings[app] != nil
                || now.timeIntervalSince(lastHeard[app] ?? .distantPast) < Self.lingering
        }
        .map { app in
            Row(id: app, name: apps.first { $0.bundleIdentifier == app }?.localizedName ?? app, isPlaying: playing[app] == true)
        }
        .sorted(by: order)
    }

    private func order(_ lhs: Row, _ rhs: Row) -> Bool {
        let left = pinned.firstIndex(of: lhs.id) ?? .max, right = pinned.firstIndex(of: rhs.id) ?? .max
        if left != right { return left < right }
        if lhs.isPlaying != rhs.isPlaying { return lhs.isPlaying }
        return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
    }

    /// The regular app a sound process belongs to (the longest matching bundle ID).
    static func owner(of processID: String, among apps: [NSRunningApplication]) -> String? {
        apps.compactMap(\.bundleIdentifier)
            .filter { AudioProcesses.belongs(processID, to: $0) }
            .max { $0.count < $1.count }
    }

    private func applyTaps(entries: [AudioProcesses.Entry], running: Set<String>) {
        let outputs = Set(SoundOutputs.list().compactMap { SoundOutputs.uid(of: $0.id) })
        let system = SoundOutputs.current.flatMap(SoundOutputs.uid)
        for app in Set(taps.keys).subtracting(settings.keys.filter(running.contains)) { taps[app] = nil }
        for (app, setting) in settings where running.contains(app) {
            // A device that went away: back to the system output (spec AV-3).
            guard let output = setting.output.flatMap({ outputs.contains($0) ? $0 : nil }) ?? system else { continue }
            let processes = AudioProcesses.objects(ofApp: app, in: entries)
            let key = processes.sorted().map(String.init).joined(separator: ",") + "|" + output
            let gain = Float(setting.muted ? 0 : setting.level)
            if let current = taps[app], current.key == key {
                current.gain.withLock { $0 = gain }
                continue
            }
            taps[app] = nil
            guard !failed.contains(key) else { continue }
            let lock = OSAllocatedUnfairLock(initialState: gain)
            let tap = ProcessTap(processes: processes, mutes: true, outputUID: output) { input, output in
                TapMath.mix(input, into: output, gain: lock.withLock { $0 })
            }
            if let tap { taps[app] = Running(tap: tap, gain: lock, key: key) } else { failed.insert(key) }
        }
    }

    private func save(_ settings: [String: Setting], key: String) {
        UserDefaults.standard.set(try? JSONEncoder().encode(settings), forKey: key)
    }
}

import AppKit

/// What any player plays, from the system's Now Playing (spec MU-11), read by the adapter Wingmate
/// loads into /usr/bin/perl. The adapter prints a line whenever it changes; nothing is logged.
@MainActor
final class NowPlayingBridge {
    struct Reading: Equatable, Sendable {
        let appID: String?
        let title: String
        let artist: String
        let album: String
        let duration: Double
        /// Seconds at `readAt`.
        let elapsed: Double
        let readAt: Date
        let isPlaying: Bool
        let identifier: String?
        /// Only when the cover changed.
        let artwork: Data?
    }

    private(set) var latest: Reading?
    var changed: () -> Void = {}
    private var process: Process?
    private var input: FileHandle?
    private var buffer = Data()
    private var restarts = 0

    static var adapter: URL? {
        Bundle.main.url(forResource: "libWingmateNowPlaying", withExtension: "dylib")
            ?? Bundle.main.privateFrameworksURL?.appendingPathComponent("libWingmateNowPlaying.dylib")
    }

    static var script: URL? { Bundle.main.url(forResource: "now-playing", withExtension: "pl") }

    static var isAvailable: Bool {
        guard let adapter, let script else { return false }
        return FileManager.default.fileExists(atPath: adapter.path) && FileManager.default.fileExists(atPath: script.path)
            && FileManager.default.isExecutableFile(atPath: "/usr/bin/perl")
    }

    func start() {
        guard process == nil, Self.isAvailable, let adapter = Self.adapter, let script = Self.script else { return }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        process.arguments = [script.path, adapter.path, "stream"]
        let output = Pipe(), input = Pipe()
        process.standardOutput = output
        process.standardInput = input
        process.standardError = FileHandle.nullDevice
        output.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            Task { @MainActor [weak self] in self?.received(data) }
        }
        process.terminationHandler = { _ in
            Task { @MainActor [weak self] in self?.ended() }
        }
        do {
            try process.run()
            self.process = process
            self.input = input.fileHandleForWriting
        } catch {
            DiagnosticsLog.append("music", "now playing adapter did not start")
        }
    }

    func stop() {
        input = nil
        process?.terminationHandler = nil
        process?.terminate()
        process = nil
    }

    /// Asks for the state again now.
    func poke() {
        try? input?.write(contentsOf: Data("\n".utf8))
    }

    private func ended() {
        process = nil
        // A crash of the adapter: tried again a few times, then left to the Spotify fallback.
        restarts += 1
        if restarts <= 3 { start() } else { DiagnosticsLog.append("music", "now playing adapter stopped") }
    }

    private func received(_ data: Data) {
        guard !data.isEmpty else { return }
        buffer.append(data)
        while let newline = buffer.firstIndex(of: 0x0A) {
            let line = buffer[buffer.startIndex..<newline]
            buffer.removeSubrange(buffer.startIndex...newline)
            if let reading = Self.parse(Data(line), now: Date()) {
                latest = reading.title.isEmpty ? nil : reading
                changed()
            }
        }
    }

    nonisolated static func parse(_ line: Data, now: Date) -> Reading? {
        guard let json = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any] else { return nil }
        let pid = (json["pid"] as? NSNumber)?.int32Value ?? 0
        let appID = pid > 0 ? NSRunningApplication(processIdentifier: pid)?.bundleIdentifier : nil
        let rate = (json["PlaybackRate"] as? NSNumber)?.doubleValue
        let playing = (json["playing"] as? NSNumber)?.boolValue ?? ((rate ?? 0) > 0)
        var elapsed = (json["ElapsedTime"] as? NSNumber)?.doubleValue ?? 0
        // The elapsed time is from the moment in "Timestamp": brought to now while playing.
        if playing, let stamp = (json["Timestamp"] as? NSNumber)?.doubleValue, stamp > 0 {
            elapsed += max(now.timeIntervalSince1970 - stamp, 0) * (rate ?? 1)
        }
        return Reading(
            appID: appID, title: json["Title"] as? String ?? "", artist: json["Artist"] as? String ?? "",
            album: json["Album"] as? String ?? "", duration: (json["Duration"] as? NSNumber)?.doubleValue ?? 0,
            elapsed: elapsed, readAt: now, isPlaying: playing,
            identifier: (json["UniqueIdentifier"] as? NSNumber)?.stringValue ?? json["ContentItemIdentifier"] as? String,
            artwork: (json["ArtworkData"] as? String).flatMap { Data(base64Encoded: $0) }
        )
    }

    /// toggle, next, previous or seek:<seconds>, sent through the adapter.
    static func send(_ command: String) {
        guard isAvailable, let adapter, let script else { return }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        process.arguments = [script.path, adapter.path, "send"]
        process.environment = ["WINGMATE_NOW_PLAYING_COMMAND": command]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try? process.run()
    }
}

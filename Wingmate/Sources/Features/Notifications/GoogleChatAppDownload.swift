import AppKit

/// Downloads the newest native Google Chat app from its GitHub releases and puts it in place
/// of the installed one, or in /Applications (spec GW-46).
enum GoogleChatAppDownload {
    struct Release: Equatable, Sendable {
        let version: String
        let archive: URL
        let checksums: URL
    }

    static let bundleID = "local.gchat.GoogleChat"
    static let latestRelease = URL(string: "https://api.github.com/repos/Kera77/G-Chat/releases/latest")

    /// The installed app, if any.
    @MainActor static var installedURL: URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
    }

    @MainActor static var installedVersion: String? {
        installedURL.flatMap(version(ofAppAt:))
    }

    /// Read from the disk: `Bundle` keeps an app's first version until Wingmate quits (spec GW-47).
    static func version(ofAppAt app: URL) -> String? {
        NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist"))?["CFBundleShortVersionString"] as? String
    }

    /// The release's version, its zip and its checksums, from GitHub's answer.
    static func release(fromJSON data: Data) -> Release? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = object["tag_name"] as? String,
              let assets = object["assets"] as? [[String: Any]] else { return nil }
        func url(_ matches: (String) -> Bool) -> URL? {
            assets.first { ($0["name"] as? String).map(matches) == true }
                .flatMap { $0["browser_download_url"] as? String }
                .flatMap(URL.init(string:))
        }
        guard let archive = url({ $0.hasSuffix(".zip") }), let sums = url({ $0 == "SHA256SUMS.txt" }) else { return nil }
        return Release(version: tag.trimmingCharacters(in: CharacterSet(charactersIn: "vV")), archive: archive, checksums: sums)
    }

    static func latest() async throws -> Release {
        guard let url = latestRelease, let release = release(fromJSON: try await UpdateInstaller.fetch(url)) else {
            throw UpdateInstaller.Failure(message: "No Google Chat release found.")
        }
        return release
    }

    /// Downloads, checks the checksum and the bundle, quits the running app, replaces it and opens the new one.
    @MainActor static func install(_ release: Release) async throws {
        let (archive, _) = try await URLSession.shared.data(from: release.archive)
        let (sums, _) = try await URLSession.shared.data(from: release.checksums)
        let expected = UpdateLogic.expectedHash(
            forFile: release.archive.lastPathComponent, inChecksums: String(bytes: sums, encoding: .utf8) ?? ""
        )
        guard let expected, expected == UpdateLogic.sha256(of: archive) else {
            throw UpdateInstaller.Failure(message: "The download does not match its checksum.")
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("gchat-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let zip = folder.appendingPathComponent(release.archive.lastPathComponent)
        try archive.write(to: zip)
        let app = folder.appendingPathComponent("Google Chat.app")
        guard await ditto(["-x", "-k", zip.path, folder.path]),
              Bundle(url: app)?.bundleIdentifier == bundleID else {
            throw UpdateInstaller.Failure(message: "The download is not the Google Chat app.")
        }
        // The same certificate signs both apps; checked before the running one is touched (spec GW-48).
        guard await Task.detached(operation: { UpdateLogic.isSignedLikeRunningApp(appAt: app, identifier: bundleID) }).value else {
            throw UpdateInstaller.Failure(message: "The download is not signed like this copy of Wingmate.")
        }
        let target = installedURL ?? URL(fileURLWithPath: "/Applications/Google Chat.app")
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
        running.forEach { $0.terminate() }
        for _ in 0..<50 where running.contains(where: { !$0.isTerminated }) { try await Task.sleep(for: .milliseconds(100)) }
        try? FileManager.default.removeItem(at: target)
        guard await ditto([app.path, target.path]) else {
            throw UpdateInstaller.Failure(message: "Could not copy Google Chat to \(target.deletingLastPathComponent().path).")
        }
        DiagnosticsLog.append("google-chat-web", "app \(release.version) installed")
        _ = try? await NSWorkspace.shared.openApplication(at: target, configuration: NSWorkspace.OpenConfiguration())
    }

    /// Off the main thread: unpacking takes a moment.
    private static func ditto(_ arguments: [String]) async -> Bool {
        await Task.detached { ProcessRunner.run("/usr/bin/ditto", arguments, timeout: 120)?.succeeded == true }.value
    }
}

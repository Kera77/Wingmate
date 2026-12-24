import AppKit

/// A zip unzipped by Wingmate itself, next to it, without Archive Utility or a Finder window;
/// a password asked in the system's usual dialog (spec FT-44…FT-48).
@MainActor
enum TrayUnzip {
    enum Outcome: Sendable, Equatable {
        case done(URL)
        case needsPassword
        case wrongPassword
        case failed
    }

    /// The password dialog is up: the notch stays open (spec FT-47).
    private(set) static var isAsking = false
    private static var running: Set<URL> = []

    static func isZip(_ url: URL) -> Bool { url.pathExtension.lowercased() == "zip" }

    /// A folder to step into; an app or another package opens as a file.
    static func isFolder(_ url: URL) -> Bool {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
        return values?.isDirectory == true && values?.isPackage != true
    }

    /// A double click on a folder or a zip: shown in the large view, a zip unzipped first, what came
    /// out of a tray zip kept in the Tray too (spec FT-44…FT-46). Nil for other files.
    static func opener(for url: URL, store: TrayStore, inTray: Bool, browse: @escaping (URL) -> Void) -> (() -> Void)? {
        if isFolder(url) { return { browse(url) } }
        guard isZip(url) else { return nil }
        return {
            unzip(url, report: store.fileActions.report) { result in
                if inTray { store.add([result]) }
                browse(isFolder(result) ? result : result.deletingLastPathComponent())
            }
        }
    }

    /// Unzips next to the zip and hands over what came out; reports progress and failure in the
    /// Tray's bar. Nothing is handed over when cancelled or failed.
    static func unzip(_ zip: URL, report: @escaping (String) -> Void, done: @escaping (URL) -> Void) {
        Task { if let url = await unzip(zip, report: report) { done(url) } }
    }

    /// What came out; nil when cancelled or failed.
    static func unzip(_ zip: URL, report: @escaping (String) -> Void) async -> URL? {
        guard running.insert(zip).inserted else { return nil }
        defer { running.remove(zip) }
        report("Unzipping…")
        var outcome = await Task.detached(priority: .userInitiated) { extract(zip, password: nil) }.value
        while outcome == .needsPassword || outcome == .wrongPassword {
            guard let password = askPassword(for: zip, wrong: outcome == .wrongPassword) else {
                report("")
                return nil
            }
            outcome = await Task.detached(priority: .userInitiated) { extract(zip, password: password) }.value
        }
        guard case .done(let url) = outcome else {
            report("Can't unzip \(zip.lastPathComponent)")
            return nil
        }
        report("")
        return url
    }

    /// The system's usual password dialog; the password is never kept or logged (spec FT-47).
    private static func askPassword(for zip: URL, wrong: Bool) -> String? {
        let alert = NSAlert()
        alert.messageText = "“\(zip.lastPathComponent)” is protected with a password"
        alert.informativeText = wrong ? "Wrong password. Try again." : "Enter the password to unzip it."
        alert.icon = NSImage(systemSymbolName: "lock.fill", accessibilityDescription: nil)
        alert.addButton(withTitle: "Open")
        alert.addButton(withTitle: "Cancel")
        let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        isAsking = true
        defer { isAsking = false }
        NSApp.activate()
        return alert.runModal() == .alertFirstButtonReturn ? field.stringValue : nil
    }

    /// Into a hidden folder beside the zip first, so a failed or wrong-password try leaves nothing
    /// behind (spec FT-48). The password goes in on stdin, never on the command line.
    nonisolated static func extract(_ zip: URL, password: String?) -> Outcome {
        let parent = zip.deletingLastPathComponent()
        let staging = parent.appendingPathComponent(".wingmate-unzip-\(UUID().uuidString)")
        // ditto's words for a missing password differ between macOS versions; the zip itself says it.
        if password == nil, isEncrypted(zip) { return .needsPassword }
        defer { try? FileManager.default.removeItem(at: staging) }
        guard (try? FileManager.default.createDirectory(at: staging, withIntermediateDirectories: false)) != nil else { return .failed }
        let result = if let password {
            // bsdtar reads the passphrase from stdin when it has no terminal.
            ProcessRunner.run("/usr/bin/bsdtar", ["-xf", zip.path, "-C", staging.path], timeout: 600, input: Data((password + "\n").utf8))
        } else {
            ProcessRunner.run("/usr/bin/ditto", ["-x", "-k", zip.path, staging.path], timeout: 600)
        }
        guard let result else { return .failed }
        guard result.succeeded else { return outcome(ofError: result.errorText) }
        return place(staging, named: zip.deletingPathExtension().lastPathComponent, in: parent).map(Outcome.done) ?? .failed
    }

    /// The first entry's header has the encryption flag (bit 0 of its general purpose flags).
    /// shortcut: only the first entry is looked at; a zip with only later entries encrypted falls back on ditto's words.
    nonisolated static func isEncrypted(_ zip: URL) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: zip) else { return false }
        defer { try? handle.close() }
        guard let head = try? handle.read(upToCount: 8), head.count == 8 else { return false }
        return head.starts(with: [0x50, 0x4B, 0x03, 0x04]) && head[head.startIndex + 6] & 1 == 1
    }

    /// ditto names a missing password, bsdtar a wrong passphrase.
    nonisolated static func outcome(ofError text: String) -> Outcome {
        let text = text.lowercased()
        if text.contains("passphrase") { return .wrongPassword }
        if text.contains("password") || text.contains("encryption") { return .needsPassword }
        return .failed
    }

    /// Like the Finder: a single item comes out next to the zip, several in a folder named after it.
    nonisolated static func place(_ staging: URL, named name: String, in parent: URL) -> URL? {
        let files = FileManager.default
        try? files.removeItem(at: staging.appendingPathComponent("__MACOSX"))
        try? files.removeItem(at: staging.appendingPathComponent(".DS_Store"))
        let items = (try? files.contentsOfDirectory(at: staging, includingPropertiesForKeys: nil)) ?? []
        let source = items.count == 1 ? items[0] : staging
        let target = TrayStore.freeName(for: items.count == 1 ? items[0].lastPathComponent : name, in: parent)
        return (try? files.moveItem(at: source, to: target)) == nil ? nil : target
    }
}

import AppKit

private struct CheckboxRequest: Encodable {
    let operation: String
    let name: String
    var parts: [String] = []

    enum CodingKeys: String, CodingKey {
        case operation = "op"
        case name
        case parts
    }
}

/// The shortcut that writes Apple Notes' own checkboxes, which Notes takes from no other app
/// but Shortcuts (spec J-31). It comes with the app (scripts/checkbox-shortcut.py builds it); the user
/// adds it once.
enum NotesCheckboxHelper {
    static let name = "Wingmate Checkboxes"
    private static let tool = "/usr/bin/shortcuts"

    /// Notes takes Markdown, and so checkboxes, from macOS 26 on.
    static var isSupported: Bool {
        if #available(macOS 26, *) { true } else { false }
    }

    /// Opens the shortcut in Shortcuts, where the user adds it.
    @MainActor
    static func offerToAdd() {
        guard let file = Bundle.main.url(forResource: name, withExtension: "shortcut") else { return }
        NSWorkspace.shared.open(file)
    }

    /// Blocking, as the one below: on the bridge's queue only.
    static func isInstalled() -> Bool {
        guard isSupported, let result = ProcessRunner.run(tool, ["list"], timeout: 10), result.succeeded else { return false }
        return (String(bytes: result.output, encoding: .utf8) ?? "").components(separatedBy: "\n").contains(name)
    }

    /// Adds the Markdown to the note with this title, and only if it has nothing but its title.
    static func write(title: String, parts: [String]) throws {
        guard try run(CheckboxRequest(operation: "write", name: title, parts: parts)).contains("written") else {
            throw NotesBridgeError.failed("The note was not found in Shortcuts")
        }
    }

    private static func run(_ request: CheckboxRequest) throws -> String {
        let folder = FileManager.default.temporaryDirectory.appending(path: "wingmate-notes-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        defer { try? FileManager.default.removeItem(at: folder) }
        let input = folder.appending(path: "in.json")
        let output = folder.appending(path: "out.txt")
        try JSONEncoder().encode(request).write(to: input)
        // Long: the first run waits for the user to allow it.
        guard let result = ProcessRunner.run(tool, ["run", name, "-i", input.path, "-o", output.path], timeout: 60) else {
            throw NotesBridgeError.failed("Shortcuts could not start")
        }
        guard !result.timedOut else { throw NotesBridgeError.failed("Shortcuts did not answer: allow \(name) when it asks") }
        guard result.succeeded else { throw NotesBridgeError.failed(result.errorText) }
        return (try? String(contentsOf: output, encoding: .utf8)) ?? ""
    }
}

extension NotesBridge {
    func hasCheckboxHelper() async -> Bool {
        (try? await onQueue { NotesCheckboxHelper.isInstalled() }) ?? false
    }

    /// Writes the note with real checkboxes: first its title alone, then the rest through the helper.
    /// When anything goes wrong the whole text goes back with ○ and ◉ lines, so nothing is lost.
    func saveWithCheckboxes(
        _ id: String, html: String, parts: [String], text: String, expectedModified: Double?
    ) async throws -> NoteSaveResult {
        let title = html.range(of: "</div>").map { String(html[..<$0.upperBound]) } ?? html
        let cleared = try await save(id, html: title, expectedModified: expectedModified)
        if cleared.conflict { return cleared }
        do {
            let name = cleared.name ?? ""
            try await onQueue { try NotesCheckboxHelper.write(title: name, parts: parts) }
            let written = try await note(id)
            guard NativeNote.sameText(written.text, asWritten: text) else {
                throw NotesBridgeError.failed("Notes changed the text, so the checkboxes are kept as circles")
            }
            return NoteSaveResult(conflict: false, modified: written.modified, name: written.name)
        } catch {
            _ = try await save(id, html: html, expectedModified: nil)
            throw error
        }
    }
}

/// Reading and writing notes with checkboxes (spec J-31).
extension NotesStore {
    private static let unfinishedKey = "notesUnfinishedWrite"
    /// macOS shows a live activity for each run of the shortcut: one run after a longer pause, or when
    /// the note or the notch is left (spec J-33).
    static let shortcutSaveDelay: Duration = .seconds(20)

    /// A note with lists, links or checkboxes as the editor's lines.
    struct NativeHTML {
        let html: String
        /// Why it cannot be edited as it is; nil when it can.
        var readOnlyReason: String?
        var hasCheckboxes = false
    }

    /// Nil for a note without them, and for one that cannot be written back. The shortcut never runs
    /// here: opening a note would show its live activity (spec J-33, J-34).
    func nativeHTML(of detail: NoteDetail) async -> NativeHTML? {
        guard !detail.locked, detail.attachments == 0 else { return nil }
        let body = detail.body
        guard NoteHTML.isRich(html: body) else {
            if NativeNote.hasCheckboxes(detail.text) { _ = await offerHelper(for: detail.id) }
            return nil
        }
        guard NativeNote.isWritable(html: body) else { return nil }
        guard let checks = NativeNote.mayHaveCheckboxes(html: body) ? await bridge.checks(of: detail) : [] else {
            let canRead = await bridge.canReadNotesFile()
            if selection == .note(detail.id) { needsDiskAccess = !canRead }
            return NativeNote.linedHTML(body).map { NativeHTML(html: $0, readOnlyReason: "Read-only: its lists may be checkboxes") }
        }
        if checks.allSatisfy({ $0 == nil }) { return NativeNote.linedHTML(body).map { NativeHTML(html: $0) } }
        guard let prefixes = NativeNote.prefixes(in: body, checks: checks) else { return nil }
        guard let html = NativeNote.html(body, prefixes: prefixes) else {
            let reason = "Read-only: checkboxes with indented lists, links or underline"
            return NativeNote.lined(body, prefixes: prefixes).map { NativeHTML(html: $0, readOnlyReason: reason) }
        }
        let isInstalled = await offerHelper(for: detail.id)
        return NativeHTML(
            html: html, readOnlyReason: isInstalled ? nil : "Read-only: contains Apple Notes checkboxes", hasCheckboxes: true
        )
    }

    /// Whether the helper shortcut is there; when not, the note shows the offer to add it (spec J-32).
    private func offerHelper(for id: String) async -> Bool {
        let isInstalled = await bridge.hasCheckboxHelper()
        if selection == .note(id) { needsCheckboxHelper = !isInstalled && NotesCheckboxHelper.isSupported }
        return isInstalled
    }

    /// Waits until the write under way ended: the note is without its text meanwhile.
    func checkboxWriteEnded() async {
        while let checkboxWrite { _ = await checkboxWrite.result }
    }

    func write(_ snapshot: NSAttributedString, to id: String, expectedModified: Double?) async throws -> NoteSaveResult {
        let html = hasNativeLists ? NativeNote.listHTML(from: snapshot) : RichNoteFormat.html(from: snapshot)
        let text = snapshot.string
        // Only checkboxes need the shortcut: macOS shows a live activity for each run of it (spec J-33).
        let hasCheckboxes = NativeNote.hasCheckboxes(text)
        var isInstalled = hasCheckboxes && savesByShortcut
        if hasCheckboxes, !isInstalled { isInstalled = await bridge.hasCheckboxHelper() }
        if hasCheckboxes, selection == .note(id) { needsCheckboxHelper = !isInstalled && NotesCheckboxHelper.isSupported }
        guard isInstalled, let parts = NativeNote.markdown(from: snapshot) else {
            // What Markdown cannot carry is saved with circles, so no text or formatting is lost.
            if selection == .note(id) { savesByShortcut = false }
            return try await bridge.save(id, html: html, expectedModified: expectedModified)
        }
        // Kept until it is done: Wingmate may quit while the note is without its text.
        UserDefaults.standard.set([id, html, text], forKey: Self.unfinishedKey)
        let write = Task {
            try await bridge.saveWithCheckboxes(id, html: html, parts: parts, text: text, expectedModified: expectedModified)
        }
        checkboxWrite = write
        let result = await write.result
        checkboxWrite = nil
        switch result {
        case .success(let saved):
            UserDefaults.standard.removeObject(forKey: Self.unfinishedKey)
            if !saved.conflict, selection == .note(id) {
                hasNativeLists = true
                savesByShortcut = true
            }
        case .failure:
            await finishInterruptedWrite()
            // The text went back by Wingmate's own hand: no change made elsewhere.
            if let after = try? await bridge.note(id), NativeNote.hasCheckboxes(after.text), selection == .note(id) {
                loadedModified = after.modified
            }
        }
        return try result.get()
    }

    /// Puts back the text of a note whose write Wingmate did not live to finish.
    func finishInterruptedWrite() async {
        guard checkboxWrite == nil, let kept = UserDefaults.standard.stringArray(forKey: Self.unfinishedKey), kept.count == 3,
              let detail = try? await bridge.note(kept[0])
        else { return }
        // One edited since stays as it is.
        if NativeNote.isUnfinished(detail.text, of: kept[2]) {
            guard (try? await bridge.save(kept[0], html: kept[1], expectedModified: nil)) != nil else { return }
        }
        UserDefaults.standard.removeObject(forKey: Self.unfinishedKey)
    }

    /// Looks every few seconds while the offer shows, so it goes as soon as the shortcut is added,
    /// here or in Settings (spec J-32).
    func waitForCheckboxHelper() async {
        while needsCheckboxHelper, !Task.isCancelled {
            if await bridge.hasCheckboxHelper(), !Task.isCancelled {
                needsCheckboxHelper = false
                if readOnlyReason != nil, case .note(let id) = selection { await loadNote(id) }
                return
            }
            try? await Task.sleep(for: .seconds(3))
        }
    }
}

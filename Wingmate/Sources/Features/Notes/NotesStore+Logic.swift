import AppKit

/// The notes store's pure helpers.
extension NotesStore {
    /// The text as paragraphs after the existing HTML.
    nonisolated static func appending(_ text: String, to html: String) -> String {
        let paragraphs = text.components(separatedBy: .newlines).map { line in
            let escaped = line
                .replacingOccurrences(of: "&", with: "&amp;")
                .replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;")
            return "<div>\(escaped.isEmpty ? "<br>" : escaped)</div>"
        }
        return html + paragraphs.joined()
    }

    /// The account's default "Notes" folder, otherwise the first one.
    nonisolated static func defaultFolder(in folders: [NotesFolder]) -> NotesFolder? {
        // All iCloud first, like Notes' own sidebar (spec J-14).
        folders.first { $0.isAll && $0.account == "iCloud" } ?? folders.first(where: \.isAll)
            ?? folders.first { ["Notes", "Jegyzetek"].contains($0.name) } ?? folders.first
    }

    nonisolated static func readOnlyReason(for detail: NoteDetail) -> String? {
        if detail.locked {
            return "Locked note: open it in Notes"
        }
        if detail.attachments > 0 || NoteHTML.isRich(html: detail.body) {
            return Checklist.hasOnlyLists(html: detail.body) && detail.attachments == 0
                ? "Read-only: contains an Apple Notes list" : "Read-only: contains an image, table or link"
        }
        return nil
    }
}

extension NotesStore {
    var isEditable: Bool {
        access == .ready && !isLoadingNote && readOnlyReason == nil
    }

    var hasUnsavedEdits: Bool { saveState == .pending || saveState == .saving }

    /// Already shown as it is in Notes. A read-only note is read again: what kept it so may be gone
    /// (the helper shortcut added, Full Disk Access given).
    func isUnchanged(_ detail: NoteDetail) -> Bool {
        guard detail.modified == loadedModified, readOnlyReason == nil, !needsCheckboxHelper else { return false }
        switch saveState {
        case .idle, .saved: return true
        default: return false
        }
    }

    var selectedFolder: NotesFolder? {
        folders.first { $0.id == selectedFolderID }
    }

    /// Accounts with their folders, in Notes' order.
    var foldersByAccount: [(account: String, folders: [NotesFolder])] {
        var order: [String] = []
        var grouped: [String: [NotesFolder]] = [:]
        for folder in folders {
            if grouped[folder.account] == nil { order.append(folder.account) }
            grouped[folder.account, default: []].append(folder)
        }
        return order.map { ($0, grouped[$0] ?? []) }
    }

    /// Notes deleted in Notes leave the list right away: called every few seconds while it shows (spec J-15).
    func refreshList() async {
        guard access == .ready else { return }
        let listed = Set(notes.map(\.id))
        await loadNotes()
        await refreshFavorites(listed: true)
        // The open note left the list: deleted in Notes, so the scratchpad opens instead.
        if case .note(let id) = selection, listed.contains(id), !notes.contains(where: { $0.id == id }),
           saveState != .pending, saveState != .saving {
            await loadNote(id)
        } else if case .note(let id) = selection, let shown = notes.first(where: { $0.id == id }), shown.modified != loadedModified {
            // Written in Notes: shown here within seconds, so typing here does not run into it (spec J-37).
            await refreshOpenNote()
        }
    }

    /// Reads the open note again; it changes here only if it changed in Notes and nothing was typed here since.
    func refreshOpenNote() async {
        // Text not yet in Notes (a conflict, a failed save) is never replaced.
        guard access == .ready, case .note(let id) = selection, loadedModified != nil, checkboxWrite == nil else { return }
        switch saveState {
        case .idle, .saved: await loadNote(id, refreshing: true)
        case .pending, .saving, .conflict, .failed: return
        }
    }
}

extension NotesStore {
    /// Plain text typed in an editor.
    func edit(_ newText: String) {
        edit(RichNoteFormat.plain(newText))
    }

    /// What is wrong with the open note, or why it cannot be edited; nil when all is well (spec J-27).
    var notice: (text: String, isProblem: Bool)? {
        if let readOnlyReason { return (readOnlyReason, false) }
        switch saveState {
        case .conflict: return ("Changed in Notes meanwhile", true)
        case .failed(let error): return ("Error: \(error)", true)
        case .idle, .pending, .saving, .saved: return nil
        }
    }

    /// Saves pending edits right away (before switching notes).
    func flush() async {
        if saveState == .pending {
            saveTask?.cancel()
            await save(force: false)
        }
        keepFailedMeetingText()
    }

    /// After a conflict: replace the version in Notes with the text here.
    func overwriteNotes() {
        saveTask?.cancel()
        Task { await save(force: true) }
    }

    func openInNotes() {
        guard case .note(let id) = selection else { return }
        Task {
            await flush()
            try? await bridge.show(id)
        }
    }

    func openAutomationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Text from the clipboard or another app's selection, added to the end of the scratchpad,
    /// which is then shown (spec J-13).
    func addToScratchpad(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        keepInScratchpad(trimmed)
        // Showing the scratchpad loads the new text with it.
        selectDraft()
    }
}

extension NotesStore {
    func openNote(_ id: String) async {
        defaults.set(id, forKey: Key.note)
        show(.note(id), content: RichNoteFormat.plain(""))
        await loadNote(id)
    }

    /// After a conflict: discard local edits and load the version in Notes.
    func reloadFromNotes() {
        guard case .note(let id) = selection else { return }
        saveTask?.cancel()
        Task { await loadNote(id) }
    }

    /// The note opened last, also while an unsaved meeting note shows.
    var rememberedNote: String? { defaults.string(forKey: Key.note) }
}

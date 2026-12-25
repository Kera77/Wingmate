import AppKit
import Observation

/// State of the notes feature, shared by the notch panels and the menu bar panel (spec J-1…J-9).
@MainActor
@Observable
final class NotesStore {
    enum Access: Equatable {
        case unknown
        case loading
        case ready
        /// Automation permission for Notes is missing.
        case denied
        case failed(String)
    }

    enum Selection: Equatable {
        /// The local draft, not yet in Notes.
        case draft
        case note(String)
        /// A meeting's note nothing was saved of yet, by the event's id (spec J-21).
        case meeting(String)
    }

    enum SaveState: Equatable {
        case idle
        /// Edited, waiting for typing to pause.
        case pending
        case saving
        case saved(Date)
        /// The note changed in Notes since it was loaded; nothing was overwritten.
        case conflict
        case failed(String)
    }

    private(set) var access: Access = .unknown
    private(set) var folders: [NotesFolder] = []
    private(set) var notes: [NoteSummary] = []
    private(set) var selectedFolderID: String?
    private(set) var selection: Selection
    /// The editor's formatted text (spec J-10).
    private(set) var content: NSAttributedString

    /// Plain text of the editor.
    var text: String { content.string }
    private(set) var isLoadingNote = false
    /// Why the selected note can't be edited here, if it can't.
    private(set) var readOnlyReason: String?
    /// The body of a note that is read-only only because of its lists (spec J-12b).
    private(set) var convertibleHTML: String?
    /// Its lists are Apple Notes' own and stay that (spec J-31).
    @ObservationIgnored var hasNativeLists = false
    /// Its checkboxes are written by the helper shortcut, so it is saved less often (spec J-33).
    @ObservationIgnored var savesByShortcut = false
    /// Read-only only until the helper shortcut is added.
    var needsCheckboxHelper = false
    /// Read-only only because Notes' file cannot be read (spec J-34).
    var needsDiskAccess = false
    @ObservationIgnored var checkboxWrite: Task<NoteSaveResult, any Error>?
    private(set) var saveState: SaveState = .idle
    /// The note changed last, for the Wings (spec PV-19).
    /// Set only by `NotesStore+Latest.swift`.
    var latest: LatestNote?
    @ObservationIgnored var latestLoaded: Date?
    @ObservationIgnored var isFetchingLatest = false

    static let autosaveDelay: Duration = .milliseconds(1500)
    private static let refreshInterval: TimeInterval = 60

    enum Key {
        static let folder = "notesFolder"
        static let allFolderShown = "notesAllFolderShown"
        static let note = "notesNote"
        static let draft = "notesDraft"
        static let draftHTML = "notesDraftHTML"
    }

    let bridge = NotesBridge()
    let favorites: NoteFavorites
    let defaults: UserDefaults
    /// The local draft as HTML (formatting included).
    @ObservationIgnored private var draftHTML: String {
        didSet { defaults.set(draftHTML, forKey: Key.draftHTML) }
    }
    /// Modification time of the selected note as loaded, for conflict detection.
    var loadedModified: Double?
    /// What `NotesStore+Meeting.swift` keeps: the folder, and the note being created.
    @ObservationIgnored var meetingFolder: String?
    @ObservationIgnored var meetingCreation: Task<Void, Never>?
    @ObservationIgnored var saveTask: Task<Void, Never>?
    @ObservationIgnored var lastRefresh = Date.distantPast
    /// Counts edits, so a refresh that read the note before one does not undo it (spec J-37).
    @ObservationIgnored var edits = 0

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        favorites = NoteFavorites(defaults: defaults)
        // Older versions kept the draft as plain text.
        let draft = defaults.string(forKey: Key.draftHTML)
            ?? defaults.string(forKey: Key.draft).map { NoteHTML.html(fromPlainText: $0) } ?? ""
        draftHTML = draft
        selectedFolderID = defaults.string(forKey: Key.folder)
        if let noteID = defaults.string(forKey: Key.note) {
            selection = .note(noteID)
            content = RichNoteFormat.plain("")
        } else {
            selection = .draft
            content = Self.draftContent(draft)
        }
        // A checkbox write cut short (Wingmate quit) is put right at once, not when Notes is next opened (spec J-37).
        Task { await finishInterruptedWrite() }
    }

    // MARK: - Loading

    /// Called when a notes view becomes visible: loads, or refreshes when stale. Nothing talks
    /// to Notes before this, so the permission prompt only appears when the feature is used.
    func activate() {
        guard access != .loading else { return }
        let stale = Date().timeIntervalSince(lastRefresh) > Self.refreshInterval
        guard access != .ready || stale else {
            // What was written in Notes meanwhile shows before anything is typed here (spec J-37).
            Task { await refreshOpenNote() }
            return
        }
        Task { await reload() }
    }

    private func reload() async {
        if access != .ready { access = .loading }
        do {
            let loaded = try await bridge.folders()
            folders = loaded
            lastRefresh = Date()
            access = .ready
            await finishInterruptedWrite()
            // Once, on the update that brings it: All iCloud instead of the Notes folder (spec J-14).
            let movedToAll = defaults.bool(forKey: Key.allFolderShown)
            if !movedToAll, loaded.contains(where: \.isAll) {
                defaults.set(true, forKey: Key.allFolderShown)
                selectedFolderID = nil
            }
            if selectedFolderID == nil || !loaded.contains(where: { $0.id == selectedFolderID }) {
                selectedFolderID = Self.defaultFolder(in: loaded)?.id
                defaults.set(selectedFolderID, forKey: Key.folder)
            }
            await loadNotes()
            // Load the open note, or refresh it unless it has text not yet in Notes.
            if case .note(let id) = selection, loadedModified == nil {
                await loadNote(id)
            } else {
                await refreshOpenNote()
            }
        } catch {
            handle(error)
        }
    }

    func loadNotes() async {
        guard let folderID = selectedFolderID else {
            notes = []
            return
        }
        do {
            let loaded = try await bridge.notes(inFolder: folderID)
            if loaded != notes { notes = loaded }
        } catch {
            handle(error)
        }
    }

    /// - Parameter refreshing: the note shows already and is only looked at again: it stays as it is,
    ///   editable and without a spinner, unless it changed in Notes (spec J-36).
    func loadNote(_ id: String, refreshing: Bool = false) async {
        let refreshing = refreshing && loadedModified != nil
        let editsBefore = edits
        /// Typed on since the note was read: what is here stays.
        var isOutdated: Bool { selection != .note(id) || refreshing && (hasUnsavedEdits || edits != editsBefore) }
        isLoadingNote = !refreshing
        defer { isLoadingNote = false }
        await checkboxWriteEnded()
        do {
            let detail = try await bridge.note(id)
            guard !isOutdated else { return }
            // Deleted in Notes: in its trash, so not offered any more (spec J-15).
            if let folder = detail.folder, NotesBridge.trashFolderNames.contains(folder) {
                showDraft()
                return
            }
            if refreshing, isUnchanged(detail) { return }
            let native = await nativeHTML(of: detail)
            guard !isOutdated else { return }
            hasNativeLists = native != nil && detail.body.contains("<li")
            savesByShortcut = native?.hasCheckboxes == true && native?.readOnlyReason == nil
            readOnlyReason = native == nil ? Self.readOnlyReason(for: detail) : native?.readOnlyReason
            let listsOnly = !detail.locked && detail.attachments == 0 && Checklist.hasOnlyLists(html: detail.body)
            convertibleHTML = native.map { $0.readOnlyReason == nil ? nil : $0.html } ?? (listsOnly ? detail.body : nil)
            // Editable notes keep their formatting; read-only ones are shown as plain text.
            content = native.map { NativeNote.text(fromHTML: $0.html) } ?? (readOnlyReason == nil
                ? RichNoteFormat.attributed(fromHTML: detail.body) : RichNoteFormat.plain(detail.text))
            loadedModified = detail.modified
            saveState = .idle
        } catch {
            guard !isOutdated else { return }
            // Deleted or moved in Notes: fall back to the draft.
            showDraft()
            saveState = .failed("Can't open the note: \(error)")
        }
    }

    // MARK: - Selection

    func selectFolder(_ id: String) {
        guard id != selectedFolderID else { return }
        Task {
            await flush()
            selectedFolderID = id
            defaults.set(id, forKey: Key.folder)
            await loadNotes()
        }
    }

    func selectNote(_ id: String) {
        guard selection != .note(id) else { return }
        Task {
            await flush()
            await openNote(id)
        }
    }

    func selectDraft() {
        guard selection != .draft else { return }
        Task {
            await flush()
            showDraft()
        }
    }

    // MARK: - Editing and saving

    /// Text typed or formatted in an editor.
    func edit(_ newContent: NSAttributedString) {
        guard !newContent.isEqual(to: content), isEditable else { return }
        content = newContent
        edits += 1
        switch selection {
        case .draft:
            draftHTML = RichNoteFormat.html(from: newContent)
        case .note, .meeting:
            scheduleSave()
        }
    }

    private static func draftContent(_ html: String) -> NSAttributedString {
        // Its first line is the title, as in Notes (spec J-17).
        html.isEmpty ? RichNoteFormat.plain("") : RichNoteFormat.titled(RichNoteFormat.attributed(fromHTML: html))
    }

    func keepInScratchpad(_ text: String) {
        draftHTML = Self.appending(text, to: draftHTML)
        if selection == .draft { content = Self.draftContent(draftHTML) }
    }

    /// Saves the draft as a new note in the selected folder (spec J-4), or in the one chosen
    /// with Save to Folder (J-16).
    func saveDraftToNotes(folder: String? = nil) {
        guard selection == .draft, let folderID = folder ?? selectedFolderID,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return }
        let html = RichNoteFormat.html(from: content)
        saveState = .saving
        Task {
            do {
                let created = try await bridge.create(inFolder: folderID, html: html)
                draftHTML = ""
                didCreate(created, saving: content)
                await loadNotes()
            } catch {
                saveState = .failed("\(error)")
            }
        }
    }

    /// The text shown is now this note in Notes; typed on meanwhile, the next autosave is already scheduled.
    func didCreate(_ note: NoteSummary, saving snapshot: NSAttributedString) {
        selection = .note(note.id)
        defaults.set(note.id, forKey: Key.note)
        loadedModified = note.modified
        saveState = content.isEqual(to: snapshot) ? .saved(Date()) : .pending
        // Its circles become checkboxes with a save of their own (spec J-31).
        if NativeNote.hasCheckboxes(text) { scheduleSave() }
    }

    private func scheduleSave() {
        saveState = .pending
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: self?.savesByShortcut == true ? Self.shortcutSaveDelay : Self.autosaveDelay)
            guard !Task.isCancelled else { return }
            await self?.save(force: false)
        }
    }
}

extension NotesStore {
    func save(force: Bool) async {
        if case .meeting(let event) = selection { return await createMeetingNote(event) }
        await checkboxWriteEnded()
        guard case .note(let id) = selection, readOnlyReason == nil else { return }
        let snapshot = content
        saveState = .saving
        do {
            let result = try await write(snapshot, to: id, expectedModified: force ? nil : loadedModified)
            if result.conflict {
                DiagnosticsLog.append("notes", "save: changed in Notes meanwhile")
                saveState = .conflict
                return
            }
            loadedModified = result.modified
            if let index = notes.firstIndex(where: { $0.id == id }) {
                notes[index] = NoteSummary(id: id, name: result.name ?? NoteHTML.title(of: snapshot.string), modified: result.modified)
            }
            // Typed on while saving: the next autosave is already scheduled.
            if content.isEqual(to: snapshot), selection == .note(id) { saveState = .saved(Date()) }
        } catch {
            // Never the message: Notes may quote the note in it.
            DiagnosticsLog.append("notes", "save failed\((error as? NotesBridgeError) == .notAuthorized ? ": not authorized" : "")")
            saveState = .failed("\(error)")
        }
    }
}

// MARK: - Conflicts, navigation to Notes, helpers

extension NotesStore {
    func retry() {
        access = .unknown
        Task { await reload() }
    }

    /// Makes a note with Apple Notes lists editable: the list items become to-do items. Notes
    /// gets the new form with the first edit.
    func makeListsEditable() {
        guard let html = convertibleHTML, readOnlyReason != nil else { return }
        convertibleHTML = nil
        readOnlyReason = nil
        needsDiskAccess = false
        // Its other lists stay lists; the checkboxes keep their ticks when these are known.
        hasNativeLists = true
        content = NativeNote.text(fromHTML: Checklist.htmlByConvertingLists(html))
    }

    func showDraft() {
        defaults.removeObject(forKey: Key.note)
        show(.draft, content: Self.draftContent(draftHTML))
    }

    func show(_ selection: Selection, content: NSAttributedString) {
        self.selection = selection
        self.content = content
        readOnlyReason = nil
        convertibleHTML = nil
        hasNativeLists = false
        savesByShortcut = false
        needsCheckboxHelper = false
        needsDiskAccess = false
        loadedModified = nil
        saveState = .idle
    }

    func setSaveState(_ state: SaveState) { saveState = state }

    /// Puts the store into a loaded state without talking to Notes (tests, previews).
    func setLoadedState(
        folders: [NotesFolder],
        notes: [NoteSummary],
        selection: Selection,
        text: String,
        readOnlyReason: String? = nil
    ) {
        self.folders = folders
        self.notes = notes
        selectedFolderID = folders.first?.id
        self.selection = selection
        content = RichNoteFormat.plain(text)
        self.readOnlyReason = readOnlyReason
        access = .ready
        lastRefresh = Date()
    }

    // MARK: - Helpers

    func handle(_ error: Error) {
        if let error = error as? NotesBridgeError, error == .notAuthorized {
            access = .denied
        } else {
            access = .failed("\(error)")
        }
    }
}

import Foundation

/// The note of a meeting (spec J-21).
extension NotesStore {
    /// Opens the meeting's note, or starts one named after it; Notes gets it with the first text.
    func openMeeting(_ event: CalendarEvent) async {
        let folder = MeetingNotes.shared.folders[event.calendarID]
        meetingFolder = folders.first { $0.id == folder }?.id ?? Self.defaultFolder(in: folders)?.id
        guard selection != .meeting(event.id) else { return }
        let known = MeetingNotes.shared.notes[event.id]
        if let known, selection == .note(known) { return }
        await flush()
        await meetingCreation?.value
        await removeEmptyMeetingNote()
        if let known = MeetingNotes.shared.notes[event.id] {
            await openNote(known)
            // Deleted in Notes meanwhile: a new one starts.
            if selection == .note(known) { return }
        }
        guard !Task.isCancelled else { return }
        let title = event.title.components(separatedBy: .newlines).joined(separator: " ")
        show(.meeting(event.id), content: RichNoteFormat.titled(RichNoteFormat.plain(title + "\n")))
    }

    /// A meeting note nothing was written into goes, the note open before it comes back.
    func leaveMeeting() async {
        guard case .meeting = selection else { return }
        await flush()
        await meetingCreation?.value
        guard case .meeting = selection else { return }
        if let rememberedNote { await openNote(rememberedNote) } else { showDraft() }
    }

    /// Typed into, then emptied: the note made for the meeting goes to Notes' Recently Deleted
    /// (spec J-26). Only a note this view made, and only when Notes finds it empty too.
    func removeEmptyMeetingNote() async {
        await flush()
        await meetingCreation?.value
        guard case .note(let id) = selection, let event = MeetingNotes.shared.notes.first(where: { $0.value == id })?.key,
              canRemoveAsEmpty, await (try? bridge.deleteIfEmpty(id)) == true
        else { return }
        MeetingNotes.shared.notes[event] = nil
        if selection == .note(id) {
            // Unsaved again: text written from here on makes a new note.
            let current = content
            showDraft()
            show(.meeting(event), content: current)
            if MeetingNotes.hasBody(text) { await createMeetingNote(event) }
        }
        await loadNotes()
    }

    /// Loaded, editable, saved, and nothing under its title.
    var canRemoveAsEmpty: Bool {
        guard loadedModified != nil, isEditable, !MeetingNotes.hasBody(text) else { return false }
        switch saveState {
        case .idle, .saved: return true
        case .pending, .saving, .conflict, .failed: return false
        }
    }

    /// The scratchpad's and a new meeting note's first line is the title, the next ones body text.
    var titlesFirstLine: Bool {
        switch selection {
        case .draft, .meeting: true
        case .note: false
        }
    }

    func createMeetingNote(_ event: String) async {
        if let meetingCreation {
            // Typed on while Notes made the note: saved into it, not into a second one.
            await meetingCreation.value
            if !Task.isCancelled { await save(force: false) }
            return
        }
        guard MeetingNotes.hasBody(text) else { return setSaveState(.idle) }
        guard let meetingFolder else { return setSaveState(.failed("No folder in Notes")) }
        let snapshot = content
        setSaveState(.saving)
        let creation = Task {
            do {
                let created = try await bridge.create(inFolder: meetingFolder, html: RichNoteFormat.html(from: snapshot))
                MeetingNotes.shared.notes[event] = created.id
                if selection == .meeting(event) { didCreate(created, saving: snapshot) }
            } catch {
                if selection == .meeting(event) {
                    setSaveState(.failed("\(error)"))
                } else {
                    keepInScratchpad(snapshot.string)
                }
            }
        }
        meetingCreation = creation
        await creation.value
        meetingCreation = nil
        await loadNotes()
    }

    /// Left with a text Notes did not take: it goes to the scratchpad instead of being lost.
    func keepFailedMeetingText() {
        guard case .meeting = selection, case .failed = saveState, MeetingNotes.hasBody(text) else { return }
        keepInScratchpad(text)
        setSaveState(.idle)
    }
}

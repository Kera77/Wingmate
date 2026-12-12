import CoreGraphics
import Foundation

/// The low meeting view of Notes on this display (spec J-19…J-22).
struct MeetingNoteState {
    var isOn = false
    /// Switched on with its button, without a meeting: stays on until switched off.
    var isManual = false
    /// The meetings during which it was switched off: only another one brings it up again (spec J-28).
    /// shortcut: per display and until Wingmate quits, keep it in NotesStore if that is missed.
    var dismissed: Set<String> = []
    /// Notes shows in the open panel; the view is decided anew each time it comes up.
    var isNotesOpen = false
    /// Opened from the favorites' tile: the whole Notes with the chosen note, also during a meeting (spec HT-95).
    var opensWhole = false
    /// The meeting the note is for.
    var event: CalendarEvent?
    /// Resized only until the pointer leaves or the notch closes (spec J-20).
    var size: CGSize?
    /// When the pointer left the enlarged view.
    var leftAt: Date?
    /// Told when Notes goes away: an emptied meeting note is removed (spec J-26).
    var notesClosed: () -> Void = {}
}

extension NotchViewModel {
    /// The panel is as low as the meeting view.
    var showsMeetingNote: Bool { meetingNote.isOn && currentFeature == .notes }

    /// The meetings to choose from, also the shown one once it is over (spec J-22).
    var meetingChoices: [CalendarEvent] {
        let ongoing = ongoingMeetings()
        guard let event = meetingNote.event, !ongoing.contains(where: { $0.id == event.id }) else { return ongoing }
        return [event] + ongoing
    }

    /// Notes came up or went away: with a meeting on, it comes up in the meeting view (spec J-21).
    func followNotes() {
        let isOpen = isExpanded && !isPreview && !isShowingNotifications && currentFeature == .notes
        guard isOpen != meetingNote.isNotesOpen else { return }
        meetingNote.isNotesOpen = isOpen
        if isOpen {
            let whole = meetingNote.opensWhole
            meetingNote.opensWhole = false
            setMeetingNote(!whole && (meetingNote.isManual || ongoingMeetings().contains { !meetingNote.dismissed.contains($0.id) }))
        } else {
            // Only the Wings opened: they close when the pointer leaves.
            if isPreview, pinnedBy == .notes { isPinned = false }
            meetingNote.notesClosed()
        }
    }

    func toggleMeetingNote() {
        meetingNote.isManual = !meetingNote.isOn
        meetingNote.dismissed = meetingNote.isOn ? Set(ongoingMeetings().map(\.id)) : []
        setMeetingNote(!meetingNote.isOn)
        // Off: the module's own Pin setting again (spec J-20).
        if !meetingNote.isOn {
            isPinned = false
            pinChosenModule()
        }
        updateLarge()
    }

    private func setMeetingNote(_ isOn: Bool) {
        meetingNote.isOn = isOn
        setMeetingNoteSize(nil)
        resizingSize = nil
        let ongoing = ongoingMeetings()
        // The meeting chosen before stays while it lasts.
        if !ongoing.contains(where: { $0.id == meetingNote.event?.id }) { meetingNote.event = ongoing.first }
        if isOn { pin(by: .notes) }
    }

    func setMeetingNoteSize(_ size: CGSize?) {
        meetingNote.size = size
        meetingNote.leftAt = nil
    }

    /// The enlarged view goes back to its normal size a second after the pointer left it (spec J-20).
    /// - Returns: whether it is time to shrink.
    func meetingNoteShrinks(pointerInside: Bool, now: Date = Date()) -> Bool {
        guard showsMeetingNote, meetingNote.size != nil, resizingSize == nil else { return false }
        guard !pointerInside else {
            if meetingNote.leftAt != nil { meetingNote.leftAt = nil }
            return false
        }
        guard let leftAt = meetingNote.leftAt else {
            meetingNote.leftAt = now
            return false
        }
        return now.timeIntervalSince(leftAt) >= 1
    }

    /// As wide as a usual module, one row of a note high (spec J-19): the top row with the line of Black over
    /// glass, the page's margins and the row.
    var meetingNoteSize: CGSize {
        let top = max(geometry.blackRowHeight, geometry.menuBarHeight) + 4
        return CGSize(width: geometry.notesSize.width, height: top + 4 + MeetingNoteView.rowHeight + 12)
    }
}

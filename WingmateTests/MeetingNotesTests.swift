import AppKit
import Foundation
import Testing
@testable import Wingmate

/// The meeting view of Notes (spec J-19…J-23).
@MainActor
struct MeetingNotesTests {
    private func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "WingmateTests-\(UUID().uuidString)") ?? .standard
    }

    private func makeModel(meetings: [CalendarEvent]) -> NotchViewModel {
        let geometry = NotchGeometry.make(
            screenFrame: CGRect(x: 0, y: 0, width: 1512, height: 982), safeAreaTop: 32,
            auxiliaryLeftWidth: 663.5, auxiliaryRightWidth: 663.5, menuBarHeight: 32
        )
        let defaults = makeDefaults()
        let model = NotchViewModel(
            settings: AppSettings(defaults: defaults), geometry: geometry, screenName: "Test", moduleSizes: ModuleSizes(defaults: defaults)
        )
        model.ongoingMeetings = { meetings }
        return model
    }

    private func event(_ id: String, from start: TimeInterval, to end: TimeInterval, allDay: Bool = false) -> CalendarEvent {
        CalendarEvent(
            id: id, title: "Weekly \(id)", start: Date(timeIntervalSince1970: start), end: Date(timeIntervalSince1970: end),
            isAllDay: allDay, color: .fallback, meetingURL: nil, calendarID: "work"
        )
    }

    @Test func ongoingMeetingsNewestFirstWithoutAllDay() {
        let events = [
            event("a", from: 0, to: 100), event("b", from: 40, to: 100), event("over", from: 0, to: 50),
            event("later", from: 60, to: 100), event("day", from: 0, to: 100, allDay: true)
        ]
        #expect(MeetingNotes.ongoing(in: events, now: Date(timeIntervalSince1970: 50)).map(\.id) == ["b", "a"])
    }

    @Test func theTitleLineStaysOutOfTheText() {
        let note = RichNoteFormat.plain("Weekly\nfirst\nsecond")
        #expect(MeetingNotes.body(of: note).string == "first\nsecond")
        #expect(MeetingNotes.replacingBody(of: note, with: RichNoteFormat.plain("new")).string == "Weekly\nnew")
        #expect(MeetingNotes.replacingBody(of: RichNoteFormat.plain("Weekly"), with: RichNoteFormat.plain("new")).string == "Weekly\nnew")
        #expect(!MeetingNotes.hasBody("Weekly\n \n"))
        #expect(MeetingNotes.hasBody("Weekly\nx"))
    }

    /// Nothing written: nothing saved, the note open before comes back (spec J-21).
    @Test func anEmptyMeetingNoteIsNotSaved() async {
        let store = NotesStore(defaults: makeDefaults())
        let folder = NotesFolder(id: "f1", name: "Notes", account: "iCloud")
        store.setLoadedState(folders: [folder], notes: [], selection: .draft, text: "")
        await store.openMeeting(event("empty", from: 0, to: 1))
        #expect(store.selection == .meeting("empty"))
        #expect(store.text == "Weekly empty\n")
        #expect(store.meetingFolder == "f1")
        #expect(store.titlesFirstLine)
        await store.leaveMeeting()
        #expect(store.selection == .draft)
        #expect(store.saveState == .idle)
        #expect(MeetingNotes.shared.notes["empty"] == nil)
    }

    /// Only a loaded note without text may be removed (spec J-26).
    @Test func onlyALoadedEmptyNoteIsRemoved() {
        let store = NotesStore(defaults: makeDefaults())
        store.setLoadedState(folders: [], notes: [], selection: .note("n1"), text: "Weekly")
        #expect(!store.canRemoveAsEmpty)
        let empty = RichNoteFormat.plain("Weekly\n")
        store.show(.meeting("a"), content: empty)
        store.didCreate(NoteSummary(id: "n1", name: "Weekly", modified: 1), saving: empty)
        #expect(store.canRemoveAsEmpty)
        let written = RichNoteFormat.plain("Weekly\ntext")
        store.show(.meeting("a"), content: written)
        store.didCreate(NoteSummary(id: "n1", name: "Weekly", modified: 1), saving: written)
        #expect(!store.canRemoveAsEmpty)
    }

    /// The whole editor, also under a short text, is one text cursor area (spec D-59).
    @Test func theEditorShowsTheTextCursorAllOver() {
        let scroll = RichNoteTextView(usingTextLayoutManager: false).embedInScrollView()
        #expect(PanelCursor.isEditableText(scroll))
        #expect(!PanelCursor.isEditableText(NSScrollView()))
    }

    @Test func aMeetingOpensTheLowPinnedView() {
        let model = makeModel(meetings: [event("b", from: 1, to: 2), event("a", from: 0, to: 2)])
        model.setExpanded(true)
        model.select(.notes)
        #expect(model.showsMeetingNote)
        #expect(model.meetingNote.event?.id == "b")
        #expect(model.isPinned)
        #expect(model.openSize.height < 120)
        // Off with its button: the whole Notes, not pinned.
        model.toggleMeetingNote()
        #expect(!model.isPinned)
        #expect(model.openSize == model.geometry.notesSize)
        // Switched off it stays off during these meetings; the next one brings it up (spec J-28).
        model.select(.home)
        model.select(.notes)
        #expect(!model.showsMeetingNote)
        model.select(.home)
        model.ongoingMeetings = { [self] in [event("c", from: 1, to: 3), event("a", from: 0, to: 2)] }
        model.select(.notes)
        #expect(model.showsMeetingNote && model.meetingNote.event?.id == "c")
        model.select(.home)
        #expect(!model.isPinned)
    }

    /// A favorite chosen on the Home shows in the whole Notes, only for that opening (spec HT-95).
    @Test func aFavoriteOpensTheWholeNotesDuringAMeeting() {
        let model = makeModel(meetings: [event("a", from: 0, to: 2)])
        model.setExpanded(true)
        model.select(.home)
        model.openTile(.favoriteNotes, anchor: .center)
        #expect(model.currentFeature == .notes && !model.showsMeetingNote)
        model.select(.home)
        model.select(.notes)
        #expect(model.showsMeetingNote)
    }

    /// The unseen neighbours wait until the opening is over, or until the first step (spec RF-22).
    @Test func neighboursAreBuiltAfterTheOpening() {
        let model = makeModel(meetings: [])
        var pictures = 0
        model.passing.capture = { pictures += 1; return nil }
        model.setExpanded(true, feature: .notes)
        #expect(!model.reveal.buildsNeighbours)
        model.select(.calendar)
        #expect(model.reveal.buildsNeighbours)
        // Never seen: no picture of it.
        #expect(pictures == 0)
        // Closed, the module pointed at in the pill is prepared alone (spec D-76).
        model.setExpanded(false)
        #expect(!model.reveal.buildsNeighbours)
        model.prepareOpening(.notes)
        #expect(!model.reveal.buildsNeighbours)
    }

    @Test func theWingsAreNotPinned() {
        let model = makeModel(meetings: [event("a", from: 0, to: 2)])
        model.settings.lastFeature = .notes
        model.setExpanded(true, feature: .notes)
        model.setPreview(true)
        #expect(!model.isPinned)
        model.setPreview(false)
        #expect(model.isPinned && model.showsMeetingNote)
    }

    /// Without a meeting the button's choice stays; off, it goes back to the Pin setting (spec J-19, J-20).
    @Test func switchedOnByHandItStaysOn() {
        let model = makeModel(meetings: [])
        model.pinsModule = { $0 == .notes }
        model.setExpanded(true)
        model.select(.notes)
        #expect(!model.showsMeetingNote)
        model.toggleMeetingNote()
        model.setExpanded(false)
        model.setExpanded(true, feature: .notes)
        #expect(model.showsMeetingNote && model.isPinned)
        model.toggleMeetingNote()
        #expect(!model.showsMeetingNote && model.isPinned)
    }

    @Test func theEnlargedViewShrinksOnceThePointerLeft() {
        let model = makeModel(meetings: [event("a", from: 0, to: 2)])
        model.setExpanded(true)
        model.select(.notes)
        let normal = model.openSize
        model.resize(to: CGSize(width: normal.width, height: normal.height + 200))
        model.endResize()
        #expect(model.openSize.height == normal.height + 200)
        let now = Date()
        #expect(!model.meetingNoteShrinks(pointerInside: false, now: now))
        #expect(!model.meetingNoteShrinks(pointerInside: true, now: now.addingTimeInterval(2)))
        #expect(!model.meetingNoteShrinks(pointerInside: false, now: now.addingTimeInterval(3)))
        #expect(model.meetingNoteShrinks(pointerInside: false, now: now.addingTimeInterval(4.1)))
        // Closed while enlarged: low again at the next opening.
        model.setExpanded(false)
        model.setExpanded(true, feature: .notes)
        #expect(model.openSize == normal)
    }
}

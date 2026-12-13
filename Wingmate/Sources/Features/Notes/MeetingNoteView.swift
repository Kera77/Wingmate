import SwiftUI

/// The button between the whole Notes and its meeting view (spec J-19).
struct MeetingViewButton: View {
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "calendar.badge.clock")
                .font(.notch(size: 12, weight: .semibold))
                .foregroundStyle(isOn ? NotesWorkspaceView.accent : .white)
                .frame(width: 32, height: 22)
                .background(Capsule(style: .continuous).fill(isOn ? NotesWorkspaceView.accent.opacity(0.28) : Color.white.level(0.1)))
                .contentShape(Capsule())
        }
        .buttonStyle(.notch)
        .notchHover(.capsule)
        .help(isOn ? "Back to all notes" : "Meeting view: one low row for the meeting's note")
        .accessibilityLabel(isOn ? "Back to all notes" : "Meeting view")
    }
}

/// One low row: the note's name on the left, two lines of its text on the right (spec J-19…J-22).
struct MeetingNoteView: View {
    var store: NotesStore
    var model: NotchViewModel

    @State private var editorController = RichNoteController()
    @State private var width: CGFloat = 0
    @AppStorage(NotesDivider.shareKey) private var share = 0.0

    /// Two lines of body text.
    static let rowHeight: CGFloat = 44

    var body: some View {
        HStack(spacing: 6) {
            switch store.access {
            case .ready:
                name.frame(width: NotesWorkspaceView.sidebarWidth(for: width, share: share), alignment: .leading)
                NotesDivider(width: width)
                editor
            case .unknown, .loading:
                ProgressView().controlSize(.small)
                message("Loading notes…")
            case .denied:
                message("Wingmate needs permission to control Notes.")
                Button("Open System Settings", action: store.openAutomationSettings).controlSize(.small)
            case .failed(let error):
                message("Notes is not available. \(error)")
                Button("Retry", action: store.retry).controlSize(.small)
            }
            MeetingViewButton(isOn: true) {
                withAnimation(NotchController.animation) { model.toggleMeetingNote() }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .readWidth($width)
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .font(.notch(size: 12))
            .foregroundStyle(Color.white.level(0.6))
            .lineLimit(2)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var editor: some View {
        let isDraft = store.selection == .draft
        return RichNoteEditor(
            content: Binding(
                get: { isDraft ? store.content : MeetingNotes.body(of: store.content) },
                set: { store.edit(isDraft ? $0 : MeetingNotes.replacingBody(of: store.content, with: $0)) }
            ),
            isEditable: store.isEditable,
            isReadOnly: store.readOnlyReason != nil,
            placeholder: "Write here…",
            caretColor: NSColor(NotesWorkspaceView.accent),
            titlesFirstLine: isDraft,
            verticalInset: 1,
            controller: editorController
        )
        .overlay {
            if store.isLoadingNote { ProgressView().controlSize(.small) }
        }
    }

    // MARK: - The name

    @ViewBuilder private var name: some View {
        let meetings = model.meetingChoices
        if meetings.count > 1 {
            Menu {
                ForEach(meetings) { meeting in
                    Button { model.meetingNote.event = meeting } label: {
                        if meeting.id == model.meetingNote.event?.id {
                            Label(meeting.title, systemImage: "checkmark")
                        } else {
                            Text(meeting.title)
                        }
                    }
                }
            } label: {
                label(isMenu: true).contentShape(Rectangle())
            }
            .menuStyle(.button)
            .buttonStyle(.notch)
            .menuIndicator(.hidden)
            .notchHover(.rounded(AppleStyle.corner(7)))
            .help("\(meetings.count) meetings now: choose whose note this is")
        } else {
            label(isMenu: false)
        }
    }

    private func label(isMenu: Bool) -> some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                Text(store.selection == .draft ? "Scratchpad" : NoteHTML.title(of: store.text))
                    .font(.notch(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(status.text)
                    .font(.notch(size: 10))
                    .foregroundStyle(status.isProblem ? Color.red : Color.white.level(0.45))
                    .lineLimit(1)
                    .help(status.text)
            }
            Spacer(minLength: 0)
            if isMenu {
                Image(systemName: "chevron.up.chevron.down")
                    .font(.notch(size: 9, weight: .bold))
                    .foregroundStyle(Color.white.level(0.5))
            }
        }
        .padding(.horizontal, 8)
    }

    private var status: (text: String, isProblem: Bool) {
        if let notice = store.notice { return notice }
        switch store.selection {
        case .draft: return ("kept here until saved", false)
        case .meeting: return ("New note", false)
        case .note:
            let modified = store.loadedModified.map { Date(timeIntervalSince1970: $0 / 1000) }
            return (modified?.formatted(.relative(presentation: .named)) ?? "", false)
        }
    }
}

/// Notes feature in the notch.
struct NotesFeatureView: View {
    var store: NotesStore
    let isActive: Bool
    var model: NotchViewModel

    /// What decides the note shown: the view on or off, the meeting, and Notes being ready.
    private struct Shown: Equatable {
        let isOn: Bool
        let event: String?
        let isReady: Bool
    }

    var body: some View {
        let isOn = model.meetingNote.isOn
        let isOpen = isActive && model.meetingNote.isNotesOpen
        Group {
            if isOn {
                MeetingNoteView(store: store, model: model)
                    .onAppear { if isActive { store.activate() } }
                    .onChange(of: isActive) { _, active in if active { store.activate() } else { Task { await store.flush() } } }
            } else {
                NotesWorkspaceView(store: store, isActive: isActive) {
                    withAnimation(NotchController.animation) { model.toggleMeetingNote() }
                }
            }
        }
        .padding(.top, 4)
        .task(id: Shown(isOn: isOn, event: model.meetingNote.event?.id, isReady: isOpen && store.access == .ready)) {
            guard isOpen, store.access == .ready else { return }
            if isOn, let event = model.meetingNote.event {
                await store.openMeeting(event)
            } else {
                await store.leaveMeeting()
            }
        }
    }
}

/// Content of the notes menu bar panel.
struct NotesMenuBarView: View {
    var store: NotesStore
    var state: MenuBarPanelState

    var body: some View {
        NotesWorkspaceView(
            store: store,
            isActive: true,
            pin: PinControl(isPinned: state.isPinned) { state.isPinned.toggle() }
        )
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 14)
        .popoverChrome(arrowX: state.arrowX)
    }
}

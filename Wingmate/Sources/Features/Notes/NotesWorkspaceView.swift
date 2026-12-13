import AppKit
import SwiftUI

/// Lock control shown in the menu bar panel's bottom bar.
struct PinControl {
    let isPinned: Bool
    let toggle: () -> Void
}

/// Sidebar with folders and notes, editor, and a bottom bar (spec J-2…J-8).
struct NotesWorkspaceView: View {
    var store: NotesStore
    /// Only the visible view talks to Notes, so hidden pages don't trigger the permission prompt.
    let isActive: Bool
    var pin: PinControl?
    /// Switches to the meeting view; only in the notch (spec J-19).
    var showMeeting: (() -> Void)?

    @State private var editorController = RichNoteController()

    static var accent: Color { Color.yellow }
    /// The notes list grows with a resized module (spec RS-5).
    @State private var width: CGFloat = 0
    @AppStorage(NotesDivider.shareKey) private var share = 0.0

    /// - Parameter share: the part dragged with the line between the two sides; 0: none yet (spec J-25).
    nonisolated static func sidebarWidth(for width: CGFloat, share: Double = 0) -> CGFloat {
        guard share > 0 else { return Responsive.share(0.26, of: width, in: 140...320) }
        return Responsive.share(share, of: width, in: 90...max(90, width * 0.6))
    }

    var body: some View {
        Group {
            switch store.access {
            case .ready:
                workspace
            case .unknown, .loading:
                message(text: "Loading notes…", showsProgress: true)
            case .denied:
                accessPrompt(
                    text: "Wingmate needs permission to control Notes.\n"
                        + "System Settings › Privacy & Security › Automation › Wingmate › Notes",
                    button: "Open System Settings",
                    action: store.openAutomationSettings
                )
            case .failed(let error):
                accessPrompt(text: "Notes is not available.\n\(error)", button: "Retry", action: store.retry)
            }
        }
        .onAppear { if isActive { store.activate() } }
        .onChange(of: isActive) { _, active in
            // Leaving the notch saves at once, a note with checkboxes too (spec J-33).
            if active { store.activate() } else { Task { await store.flush() } }
        }
        // Deleted in Notes, gone here at once (spec J-15).
        .task(id: isActive) {
            while isActive, !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3))
                await store.refreshList()
            }
        }
    }

    private var workspace: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                NotesSidebar(store: store)
                    .frame(width: Self.sidebarWidth(for: width, share: share))
                NotesDivider(width: width)
                editor
            }
            if store.needsCheckboxHelper {
                CheckboxHelperStrip(store: store, isActive: isActive)
            } else if store.readOnlyReason != nil {
                ReadOnlyStrip(store: store)
            }
            bottomBar
        }
        .readWidth($width)
    }

    private var editor: some View {
        VStack(alignment: .trailing, spacing: 4) {
            HStack(spacing: 10) {
                RichNoteToolbar(controller: editorController, isEnabled: store.isEditable)
                if let showMeeting { MeetingViewButton(isOn: false, action: showMeeting) }
            }
            .padding(.trailing, 4)
            .padding(.top, 2)
            RichNoteEditor(
                content: Binding(get: { store.content }, set: { store.edit($0) }),
                isEditable: store.isEditable,
                isReadOnly: store.readOnlyReason != nil,
                placeholder: store.selection == .draft ? "New note. The first line becomes its title." : nil,
                caretColor: NSColor(Self.accent),
                titlesFirstLine: store.titlesFirstLine,
                controller: editorController
            )
            .overlay {
                if store.isLoadingNote {
                    ProgressView().controlSize(.small)
                }
            }
        }
        .padding(.leading, 6)
    }

    // MARK: - Bottom bar

    private var bottomBar: some View {
        HStack(spacing: 10) {
            // No messages here: a problem stands under the note's name (spec J-27).
            Spacer(minLength: 8)

            if store.readOnlyReason != nil, store.convertibleHTML != nil {
                Button("Make editable", action: store.makeListsEditable)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("Lets you edit it without real checkboxes: they become circles, or plain bullets when Wingmate "
                        + "can't tell them apart. Apple Notes gets this form with your first change.")
            }

            if store.saveState == .conflict {
                Button("Reload", action: store.reloadFromNotes)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("The note was changed in Notes meanwhile: show that version")
                Button("Overwrite", action: store.overwriteNotes)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("The note was changed in Notes meanwhile: replace it with the text here")
            }

            if let pin {
                Rectangle()
                    .fill(Color.white.level(0.15))
                    .frame(width: 1, height: 16)
                PinButton(isPinned: pin.isPinned, action: pin.toggle)
                    .frame(width: 30, height: 28)
                    .background(RoundedRectangle(cornerRadius: AppleStyle.corner(7), style: .continuous).fill(Color.white.level(0.14)))
            }

            switch store.selection {
            case .draft:
                saveToFolderMenu
                Button { store.saveDraftToNotes() } label: {
                    Text("Save to Notes")
                        .font(.notch(size: 12, weight: .bold))
                        .foregroundStyle(Color.black.opacity(0.85))
                        .padding(.horizontal, 14)
                        .frame(height: 28)
                        .background(RoundedRectangle(cornerRadius: AppleStyle.corner(7), style: .continuous).fill(Self.accent))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.notch)
                .notchHover(.rounded(AppleStyle.corner(7)))
                .disabled(store.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || store.selectedFolder == nil)
                .opacity(store.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.4 : 1)
                .help("New note in \"\(store.selectedFolder?.name ?? "")\"")
            case .meeting:
                EmptyView()
            case .note:
                Button(action: store.openInNotes) {
                    Label("Open in Notes", systemImage: "arrow.up.forward.app")
                        .font(.notch(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .frame(height: 28)
                        .background(RoundedRectangle(cornerRadius: AppleStyle.corner(7), style: .continuous).fill(Color.white.level(0.14)))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.notch)
                .notchHover(.rounded(AppleStyle.corner(7)))
            }
        }
        .padding(.top, 8)
    }

    private var isDraftEmpty: Bool { store.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// The scratchpad as a new note in a folder chosen here (spec J-16).
    private var saveToFolderMenu: some View {
        Menu {
            ForEach(store.foldersByAccount, id: \.account) { group in
                Section(group.account) {
                    ForEach(group.folders.filter { !$0.isAll }) { folder in
                        Button(folder.name) { store.saveDraftToNotes(folder: folder.id) }
                    }
                }
            }
        } label: {
            Label("Save to Folder", systemImage: "folder")
                .font(.notch(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(RoundedRectangle(cornerRadius: AppleStyle.corner(7), style: .continuous).fill(Color.white.level(0.14)))
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .buttonStyle(.notch)
        .notchHover(.rounded(AppleStyle.corner(7)))
        .menuIndicator(.hidden)
        .fixedSize()
        .disabled(isDraftEmpty)
        .opacity(isDraftEmpty ? 0.4 : 1)
        .help("Save as a new note in a folder you choose")
    }

    // MARK: - States

    private func message(text: String, showsProgress: Bool) -> some View {
        VStack(spacing: 8) {
            if showsProgress { ProgressView().controlSize(.small) }
            Text(text).font(.notch(size: 12, weight: .medium))
        }
        .foregroundStyle(Color.white.level(0.6))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func accessPrompt(text: String, button: String, action: @escaping () -> Void) -> some View {
        VStack(spacing: 10) {
            Text(text)
                .font(.notch(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button(button, action: action)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Folder picker, the draft, and the notes of the selected folder.
private struct NotesSidebar: View {
    var store: NotesStore
    @AppStorage("folded.notes.favorites") private var foldsFavorites = false
    @AppStorage("folded.notes.list") private var foldsNotes = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            folderMenu
            ScrollView(.vertical) {
                LazyVStack(alignment: .leading, spacing: 2) {
                    row(
                        title: "Scratchpad",
                        subtitle: "kept here until saved",
                        symbol: "square.and.pencil",
                        isSelected: store.selection == .draft,
                        action: store.selectDraft
                    )
                    if !store.favorites.notes.isEmpty {
                        FoldingHeader(title: "Favorites", isFolded: $foldsFavorites)
                            .padding(.horizontal, 8)
                            .padding(.top, 6)
                        if !foldsFavorites {
                            // Its own identity: the same note is also in the list below, and a lazy
                            // stack leaves one of two rows with the same one empty (spec J-35).
                            ForEach(store.favorites.notes, id: \.favoriteRowID) { noteRow($0, symbol: "star.fill") }
                        }
                        FoldingHeader(title: "Notes", isFolded: $foldsNotes)
                            .padding(.horizontal, 8)
                            .padding(.top, 6)
                    }
                    // Without favorites there is no title to unfold it with.
                    if !foldsNotes || store.favorites.notes.isEmpty {
                        ForEach(store.notes) { noteRow($0, symbol: nil) }
                    }
                }
            }
            .scrollIndicators(.never)
        }
        .padding(.trailing, 8)
    }

    /// A right click adds it to the favorites on top, or takes it away (spec J-35).
    private func noteRow(_ note: NoteSummary, symbol: String?) -> some View {
        let isFavorite = store.favorites.contains(note.id)
        return row(
            title: note.title,
            subtitle: note.modifiedDate.formatted(.relative(presentation: .named)),
            symbol: symbol,
            isSelected: store.selection == .note(note.id)
        ) {
            store.selectNote(note.id)
        }
        .contextMenu {
            Button(isFavorite ? "Remove from Favorites" : "Add to Favorites", systemImage: isFavorite ? "star.slash" : "star") {
                withAnimation(Motion.quick) { store.favorites.toggle(note) }
            }
        }
    }

    private var folderMenu: some View {
        Menu {
            ForEach(store.foldersByAccount, id: \.account) { group in
                Section(group.account) {
                    ForEach(group.folders) { folder in
                        Button {
                            store.selectFolder(folder.id)
                        } label: {
                            if folder.id == store.selectedFolderID {
                                Label(folder.name, systemImage: "checkmark")
                            } else {
                                Text(folder.name)
                            }
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "folder.fill")
                    .foregroundStyle(NotesWorkspaceView.accent)
                Text(store.selectedFolder?.name ?? "Folder")
                    .font(.notch(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.notch(size: 9, weight: .bold))
                    .foregroundStyle(Color.white.level(0.5))
            }
            .padding(.horizontal, 8)
            .frame(height: 26)
            .background(RoundedRectangle(cornerRadius: AppleStyle.corner(7), style: .continuous).fill(Color.white.level(0.1)))
            .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .buttonStyle(.notch)
        .notchHover(.rounded(AppleStyle.corner(7)))
        .menuIndicator(.hidden)
        .help(store.selectedFolder.map { "\($0.account) › \($0.name)" } ?? "Choose a folder")
    }

    private func row(title: String, subtitle: String, symbol: String?, isSelected: Bool, action: @escaping () -> Void) -> some View {
        let notice = isSelected ? store.notice : nil
        return Button(action: action) {
            HStack(spacing: 6) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.notch(size: 11, weight: .semibold))
                        .foregroundStyle(NotesWorkspaceView.accent)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.notch(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(notice?.text ?? subtitle)
                        .font(.notch(size: 10))
                        .foregroundStyle(notice?.isProblem == true ? Color.red : Color.white.level(0.45))
                        .lineLimit(1)
                        .help(notice?.text ?? "")
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: AppleStyle.corner(7), style: .continuous)
                    .fill(isSelected ? Theme.selectedFill : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.notch)
        .notchHover(.rounded(AppleStyle.corner(7)))
    }
}

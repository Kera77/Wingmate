import SwiftUI

/// The favorite notes; a click opens one in Notes' module (spec HT-95).
struct FavoriteNotesTile: View {
    let notes: NotesStore
    let size: TileSize
    @Environment(\.openTilePart) private var openPart

    var body: some View {
        let favorites = notes.favorites.notes
        if favorites.isEmpty {
            TileEmptyView(title: "Favorite notes", text: "Right-click a note in Notes to add it")
        } else {
            VStack(alignment: .leading, spacing: 5) {
                ForEach(favorites.prefix(size.lines)) { note in
                    Button {
                        notes.selectNote(note.id)
                        openPart(.favoriteNotes, .notes)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "star.fill")
                                .font(.notch(size: 9, weight: .semibold))
                                .foregroundStyle(NotesWorkspaceView.accent)
                            Text(note.title).font(.notch(size: 11, weight: .medium)).lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(note.title)
                }
                Spacer(minLength: 0)
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }
}

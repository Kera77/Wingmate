import Foundation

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
        // The open note left the list: deleted in Notes, so the scratchpad opens instead.
        if case .note(let id) = selection, listed.contains(id), !notes.contains(where: { $0.id == id }),
           saveState != .pending, saveState != .saving {
            await loadNote(id)
        }
    }
}

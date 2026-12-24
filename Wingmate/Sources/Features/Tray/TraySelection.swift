import AppKit
import SwiftUI

/// The files picked together in the Tray, to delete them at once (spec FT-59).
@MainActor
@Observable
final class TraySelection {
    private(set) var urls: Set<URL> = []
    /// Out of the tray only, or into the Trash.
    private(set) var isTray = true
    /// The files on show, in their order: only these can be picked.
    @ObservationIgnored private var shown: [URL] = []
    /// Where a ⇧-click's range starts.
    @ObservationIgnored private var anchor: URL?

    var isEmpty: Bool { urls.isEmpty }
    var deleteTitle: String {
        let count = urls.count > 1 ? "\(urls.count) " : ""
        return isTray ? "Remove \(count)from Tray" : "Move \(count)to Trash"
    }

    /// A file that left the view leaves the selection too, so nothing unseen is deleted.
    func show(_ files: [URL], isTray: Bool) {
        if self.isTray != isTray { clear() }
        self.isTray = isTray
        shown = files
        let left = urls.intersection(files)
        if left != urls { urls = left }
    }

    /// A ⌘-click takes one file in or out; a ⇧-click takes everything from the last clicked one.
    func click(_ url: URL, range: Bool) {
        guard let index = shown.firstIndex(of: url) else { return }
        if range, let start = anchor.flatMap(shown.firstIndex(of:)) {
            urls.formUnion(shown[min(start, index)...max(start, index)])
            return
        }
        if urls.remove(url) == nil { urls.insert(url) }
        anchor = url
    }

    /// A plain click ends the selection; the next ⇧-click starts there.
    func clear(anchor: URL? = nil) {
        self.anchor = anchor
        if !urls.isEmpty { urls = [] }
    }

    func selectAll() { urls = Set(shown) }
}

extension TrayStore {
    /// Tray files only leave the tray; a folder's files go to the Trash (spec FT-59).
    func deleteSelected() {
        let urls = selection.urls
        guard !urls.isEmpty else { return }
        let isTray = selection.isTray
        selection.clear()
        if isTray {
            remove(urls.compactMap { trayItemByURL[$0] })
        } else {
            // A file inside a picked folder goes with the folder.
            moveToTrash(urls.filter { url in !urls.contains { url.path.hasPrefix($0.path + "/") } })
        }
    }

    func moveToTrash(_ urls: [URL]) {
        NSWorkspace.shared.recycle(urls) { [weak self] _, error in
            let failed = error != nil
            Task { @MainActor in
                self?.refreshShownFiles()
                TrayBrowser.shared.reload()
                if failed { self?.fileActions.report("Some files could not be moved to the Trash.") }
            }
        }
    }

    /// ⌘A, ⌫ and Esc in the Tray; ⌫ and Esc only with files picked (spec FT-59).
    func handleKey(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        if flags == .command, event.charactersIgnoringModifiers == "a" {
            selection.selectAll()
            return true
        }
        guard flags.isEmpty, !selection.isEmpty else { return false }
        switch event.specialKey {
        case .delete?, .deleteForward?: deleteSelected()
        default:
            guard event.charactersIgnoringModifiers == "\u{1B}" else { return false }
            selection.clear()
        }
        return true
    }
}

extension TrayStore {
    /// The tray's own file; one inside an opened folder is not, nor is any in a folder's view.
    private func ownItem(_ url: URL) -> TrayItem? { selection.isTray ? trayItemByURL[url] : nil }

    func deleteTitle(dragging url: URL) -> String {
        if selection.urls.contains(url) { return selection.deleteTitle }
        return ownItem(url) == nil ? "Move to Trash" : "Remove from Tray"
    }

    /// A picked file takes the other picked ones with it (spec FT-61).
    func delete(dragging url: URL) {
        if selection.urls.contains(url) {
            deleteSelected()
        } else if let item = ownItem(url) {
            remove(item)
        } else {
            moveToTrash([url])
        }
    }
}

/// Under the files while some are picked: how many, their delete button and an X (spec FT-59).
struct TraySelectionBar: View {
    let store: TrayStore

    var body: some View {
        HStack(spacing: 8) {
            Text("\(store.selection.urls.count) selected")
            Spacer(minLength: 0)
            Button(store.selection.deleteTitle) { store.deleteSelected() }
                .buttonStyle(.notch)
                .accessibilityIdentifier("tray.deleteSelected")
            Button { store.selection.clear() } label: {
                Image(systemName: "xmark").font(.notch(size: 10, weight: .bold))
            }
            .buttonStyle(.notch)
            .help("Clear the selection")
            .accessibilityLabel("Clear the selection")
        }
        .font(.notch(size: 11))
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .frame(height: 30)
        .background(Capsule().fill(Color.white.level(0.1)))
        .transition(.opacity)
    }
}

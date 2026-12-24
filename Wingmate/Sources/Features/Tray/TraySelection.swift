import AppKit
import SwiftUI

/// The files picked together in the Tray, to delete, open, drag or copy them at once (spec FT-59, FT-65…FT-74).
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
    /// The file under the mouse: with nothing picked, ⌘C takes it (spec FT-67).
    @ObservationIgnored var pointed: URL?
    /// The clicked file, shown larger: with nothing picked, ⌘⌫ deletes it and ⌘C copies it (spec FT-58, FT-75).
    private(set) var enlarged: URL?
    /// What was picked before the last click: a ⌘-double-click's first click takes its file out (spec FT-65).
    @ObservationIgnored private var before: Set<URL> = []
    @ObservationIgnored private var ending: Task<Void, Never>?

    var isEmpty: Bool { urls.isEmpty }
    /// The picked files in the order they show.
    var ordered: [URL] { shown.filter(urls.contains) }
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
        if let enlarged, !files.contains(enlarged) { self.enlarged = nil }
    }

    enum Click { case plain, picking, opensPicked }

    /// What a click on a file does. A double click on a picked one opens them all, so a single plain
    /// click there ends the selection only once it cannot become a double click (spec FT-65).
    func click(_ url: URL, count: Int, keys: NSEvent.ModifierFlags) -> Click {
        keep()
        let picks = !keys.isDisjoint(with: [.command, .shift])
        if count == 2 {
            let picked = (urls.contains(url) ? urls : before).intersection(shown)
            if picked.count > 1, picked.contains(url) {
                urls = picked
                return .opensPicked
            }
        }
        guard count <= 2 else { return .picking }
        before = urls
        if picks {
            click(url, range: keys.contains(.shift))
            return .picking
        }
        guard urls.count > 1, urls.contains(url) else {
            clear(anchor: url)
            return .plain
        }
        ending = Task { [weak self] in
            try? await Task.sleep(for: .seconds(NSEvent.doubleClickInterval))
            guard !Task.isCancelled else { return }
            self?.clear(anchor: url)
        }
        return .picking
    }

    /// The click turned out to be a drag or a double click: the selection stays.
    func keep() { ending?.cancel() }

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
        keep()
        self.anchor = anchor
        pointed = anchor
        if anchor == nil { enlarged = nil }
        if !urls.isEmpty { urls = [] }
    }

    /// A click enlarges a file, another one puts it back.
    func enlarge(_ url: URL) { enlarged = enlarged == url ? nil : url }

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
            takeOut(urls.compactMap { trayItemByURL[$0] })
        } else {
            moveToTrash(Self.topmost(Array(urls)))
        }
    }

    func moveToTrash(_ urls: [URL]) {
        NSWorkspace.shared.recycle(urls) { [weak self] trashed, error in
            let failed = error != nil
            Task { @MainActor in
                if !trashed.isEmpty { self?.fileActions.undoable.append(.trashed(trashed)) }
                self?.refreshShownFiles()
                TrayBrowser.shared.reload()
                if failed { self?.fileActions.report("Some files could not be moved to the Trash.") }
            }
        }
    }

    /// ⌘A, ⌫ and Esc in the Tray; ⌫ and Esc only with files picked (spec FT-59). ⌘O, ⌘C, ⌘V, ⌘Z: spec FT-65, FT-67, FT-71.
    func handleKey(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        if flags == .command { return handleCommand(event.charactersIgnoringModifiers ?? "") }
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
    func ownItem(_ url: URL) -> TrayItem? { selection.isTray ? trayItemByURL[url] : nil }

    func deleteTitle(dragging url: URL) -> String {
        if selection.urls.contains(url) { return selection.deleteTitle }
        return ownItem(url) == nil ? "Move to Trash" : "Remove from Tray"
    }

    /// A picked file takes the other picked ones with it (spec FT-61).
    func delete(dragging url: URL) {
        if selection.urls.contains(url) {
            deleteSelected()
        } else if let item = ownItem(url) {
            takeOut([item])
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

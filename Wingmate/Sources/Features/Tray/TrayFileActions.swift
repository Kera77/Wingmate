import Foundation
import Observation

/// Renaming a tray file, changing its extension and converting it, with the bar that reports (spec FT-24…FT-27).
@MainActor
@Observable
final class TrayFileActions {
    enum State: Equatable {
        case idle
        /// The new name is being typed under the file (spec FT-27).
        case renaming(URL)
        case converting(URL, FileConversion.Target)
        case message(String)
        /// Renamed; Undo stays for 5 seconds.
        case renamed(original: URL, renamed: URL)
    }

    private(set) var state: State = .idle
    var draft = ""
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var clearTask: Task<Void, Never>?
    enum Undoable {
        /// Where each file was, and where it is in the Trash.
        case trashed([URL: URL])
        /// Out of the tray, with their places in it.
        case removed([(index: Int, item: TrayItem)])
    }

    /// What ⌘Z brings back, the last one first (spec FT-71).
    @ObservationIgnored var undoable: [Undoable] = []
    /// A file got a new name: the tray reads its files again.
    @ObservationIgnored var renamedFile: () -> Void = {}

    /// The bar under the files: not while a name is typed in place.
    var showsBar: Bool {
        if case .renaming = state { return false }
        return state != .idle
    }

    /// The file being renamed, for the card in the middle (spec FT-30).
    var renamingURL: URL? {
        if case let .renaming(url) = state { return url }
        return nil
    }

    func startRenaming(_ url: URL) {
        // The whole name; only the part before the extension starts selected (spec FT-30).
        draft = url.lastPathComponent
        state = .renaming(url)
    }

    func cancel() {
        task?.cancel()
        state = .idle
    }

    /// Enter in the name field (spec FT-27).
    func submit() {
        guard case let .renaming(url) = state else { return }
        let name = draft.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, !name.hasPrefix("."), !name.contains("/"), !name.contains(":") else {
            return show("Type a name without / or :")
        }
        let target = Self.renamed(url, to: name)
        guard target != url else { return cancel() }
        rename(url, to: target)
    }

    /// The new name as typed, its extension too (spec FT-30).
    nonisolated static func renamed(_ url: URL, to name: String) -> URL {
        url.deletingLastPathComponent().appendingPathComponent(name)
    }

    /// Another extension of the same type, from the menu (spec FT-24).
    func changeExtension(of url: URL, to newExtension: String) {
        rename(url, to: url.deletingPathExtension().appendingPathExtension(newExtension))
    }

    private func rename(_ url: URL, to target: URL) {
        // Only the case changes: the same file on most Mac disks, so it goes through a temporary name.
        let sameFile = target.path.lowercased() == url.path.lowercased()
        guard sameFile || !FileManager.default.fileExists(atPath: target.path) else {
            return show("A file named \(target.lastPathComponent) already exists")
        }
        do {
            if sameFile {
                let temporary = url.deletingLastPathComponent().appendingPathComponent(UUID().uuidString)
                try FileManager.default.moveItem(at: url, to: temporary)
                try FileManager.default.moveItem(at: temporary, to: target)
            } else {
                try FileManager.default.moveItem(at: url, to: target)
            }
            DiagnosticsLog.append("tray", "file renamed")
            state = .renamed(original: url, renamed: target)
            renamedFile()
            clearLater(after: 5)
        } catch {
            show("This file cannot be renamed here")
        }
    }

    func undoRename() {
        guard case let .renamed(original, renamed) = state else { return }
        try? FileManager.default.moveItem(at: renamed, to: original)
        state = .idle
        renamedFile()
    }

    /// Converts into a new file beside the original, or into the tray folder (spec FT-26).
    func convert(_ urls: [URL], to target: FileConversion.Target, store: TrayStore) {
        guard let first = urls.first else { return }
        task?.cancel()
        state = .converting(first, target)
        task = Task { [weak self] in
            var made: [URL] = []
            var failed = false
            for url in urls where !Task.isCancelled {
                do {
                    let folder = Self.destination(for: url, trayFolder: store.folder)
                    made += try await FileConversion.convert(url, to: target, into: folder)
                } catch {
                    failed = true
                }
            }
            guard !Task.isCancelled else {
                for file in made { try? FileManager.default.removeItem(at: file) }
                return
            }
            store.add(made)
            DiagnosticsLog.append("tray", "converted to \(target.rawValue): \(made.count), \(failed ? "some failed" : "all done")")
            self?.state = .idle
            if failed { self?.show("Could not convert to \(target.title)") }
        }
    }

    static func destination(for url: URL, trayFolder: URL) -> URL {
        let parent = url.deletingLastPathComponent()
        let inTray = parent.standardizedFileURL.path.hasPrefix(trayFolder.standardizedFileURL.path)
        if !inTray, FileManager.default.isWritableFile(atPath: parent.path) { return parent }
        let own = trayFolder.appendingPathComponent("Files").appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: own, withIntermediateDirectories: true)
        return own
    }

    /// A message in the bar; an empty one clears the last message.
    func report(_ text: String) {
        if !text.isEmpty { return show(text) }
        if case .message = state { state = .idle }
    }

    private func show(_ text: String) {
        state = .message(text)
        clearLater(after: 3)
    }

    private func clearLater(after seconds: Double) {
        clearTask?.cancel()
        let shown = state
        clearTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, self?.state == shown else { return }
            self?.state = .idle
        }
    }
}

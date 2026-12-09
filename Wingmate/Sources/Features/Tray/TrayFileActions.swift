import Foundation
import Observation

/// Changing a tray file's extension and converting it, with the bar that asks and reports (spec FT-24…FT-26).
@MainActor
@Observable
final class TrayFileActions {
    enum State: Equatable {
        case idle
        /// The new extension is being typed.
        case renaming(URL)
        /// The new extension makes it another type: asked first.
        case confirming(URL, String)
        case converting(URL, FileConversion.Target)
        case message(String)
        /// Renamed; Undo stays for 5 seconds.
        case renamed(original: URL, renamed: URL)
    }

    private(set) var state: State = .idle
    var draft = ""
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var clearTask: Task<Void, Never>?

    func startRenaming(_ url: URL) {
        draft = url.pathExtension
        state = .renaming(url)
    }

    func cancel() {
        task?.cancel()
        state = .idle
    }

    /// Enter in the field: renames, or asks first when the type changes.
    func submit() {
        guard case let .renaming(url) = state else { return }
        let new = draft.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "."))
        guard !new.isEmpty, !new.contains("/"), !new.contains(":") else { return show("Type an extension, such as png") }
        guard new != url.pathExtension else { return cancel() }
        if FileConversion.changesType(from: url.pathExtension, to: new) {
            state = .confirming(url, new)
        } else {
            rename(url, to: new)
        }
    }

    func rename(_ url: URL, to newExtension: String) {
        let target = url.deletingPathExtension().appendingPathExtension(newExtension)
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
            DiagnosticsLog.append("tray", "extension changed")
            state = .renamed(original: url, renamed: target)
            clearLater(after: 5)
        } catch {
            show("This file cannot be renamed here")
        }
    }

    func undoRename() {
        guard case let .renamed(original, renamed) = state else { return }
        try? FileManager.default.moveItem(at: renamed, to: original)
        state = .idle
    }

    /// Converts into a new file beside the original, or into the tray folder (spec FT-26).
    func convert(_ url: URL, to target: FileConversion.Target, store: TrayStore) {
        task?.cancel()
        state = .converting(url, target)
        let folder = Self.destination(for: url, trayFolder: store.folder)
        task = Task { [weak self] in
            do {
                let files = try await FileConversion.convert(url, to: target, into: folder)
                guard !Task.isCancelled else {
                    for file in files { try? FileManager.default.removeItem(at: file) }
                    return
                }
                store.add(files)
                DiagnosticsLog.append("tray", "converted to \(target.rawValue)")
                self?.state = .idle
            } catch is CancellationError {
                self?.state = .idle
            } catch {
                DiagnosticsLog.append("tray", "conversion to \(target.rawValue) failed")
                self?.show("Could not convert to \(target.title)")
            }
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

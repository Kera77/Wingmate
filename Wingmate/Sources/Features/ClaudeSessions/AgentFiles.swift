import Foundation
import SwiftUI

/// The files each Claude Code session has uncommitted changes in, from the records the
/// repository's agent hooks keep in ~/.claude/wingmate-agents (spec U-33). Read only while the
/// sessions list shows; a file two sessions both changed is marked.
@MainActor
@Observable
final class AgentFiles {
    static let shared = AgentFiles()

    struct Entry: Equatable, Sendable {
        /// The changed files' paths, as git shows them in that checkout.
        var files: [String] = []
        /// The ones another session changed too.
        var shared: Set<String> = []
    }

    private(set) var entries: [String: Entry] = [:]

    /// Keeps the lists current while the view that calls it is shown.
    func watch() async {
        while !Task.isCancelled {
            let read = await Task.detached(priority: .utility) { Self.read() }.value
            if read != entries { entries = read }
            try? await Task.sleep(for: .seconds(10))
        }
    }

    nonisolated static var folder: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/wingmate-agents")
    }

    /// Session id → its checkout and the files it edited, then only those still uncommitted.
    nonisolated static func read() -> [String: Entry] {
        let urls = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        var edited: [String: (root: String, files: Set<String>)] = [:]
        for url in urls where url.pathExtension == "json" {
            guard let data = try? Data(contentsOf: url),
                  let record = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let session = record["session"] as? String, let root = record["root"] as? String,
                  let files = record["files"] as? [String: Any], !files.isEmpty
            else { continue }
            edited[session] = (root, Set(files.keys))
        }
        var changed: [String: Set<String>] = [:]
        for root in Set(edited.values.map(\.root)) { changed[root] = uncommitted(in: root) }
        let pending = edited.mapValues { record in record.files.intersection(changed[record.root] ?? []) }
        return entries(pending, relativeTo: edited.mapValues(\.root))
    }

    /// Files marked where two sessions' pending sets meet.
    nonisolated static func entries(_ pending: [String: Set<String>], relativeTo roots: [String: String]) -> [String: Entry] {
        var result: [String: Entry] = [:]
        for (session, files) in pending where !files.isEmpty {
            let others = pending.filter { $0.key != session }.values.reduce(into: Set<String>()) { $0.formUnion($1) }
            let prefix = (roots[session] ?? "") + "/"
            let relative = { (path: String) in path.hasPrefix(prefix) ? String(path.dropFirst(prefix.count)) : path }
            result[session] = Entry(files: files.map(relative).sorted(), shared: Set(files.intersection(others).map(relative)))
        }
        return result
    }

    /// The checkout's uncommitted files, as full paths.
    nonisolated static func uncommitted(in root: String) -> Set<String> {
        guard let result = ProcessRunner.run("/usr/bin/git", ["-C", root, "status", "--porcelain"], timeout: 5),
              result.succeeded, let text = String(bytes: result.output, encoding: .utf8)
        else { return [] }
        return Set(text.split(separator: "\n").compactMap { line in
            guard line.count > 3 else { return nil }
            let path = String(line.dropFirst(3))
            return root + "/" + (path.components(separatedBy: " -> ").last ?? path)
        })
    }
}

/// Under a session: the files it has uncommitted changes in; orange when another session
/// changed one of them too (spec U-33).
struct AgentFilesLine: View {
    let entry: AgentFiles.Entry

    var body: some View {
        let names = (entry.shared.isEmpty ? entry.files : entry.shared.sorted()).map { ($0 as NSString).lastPathComponent }
        let shown = names.prefix(3).joined(separator: ", ") + (names.count > 3 ? " +\(names.count - 3)" : "")
        Label(entry.shared.isEmpty ? "Changed: \(shown)" : "Another session changed it too: \(shown)",
              systemImage: entry.shared.isEmpty ? "doc.text" : "exclamationmark.triangle.fill")
            .font(.notch(size: 10))
            .foregroundStyle(entry.shared.isEmpty ? Color.white.level(0.45) : .orange)
            .lineLimit(1)
            .truncationMode(.middle)
            .help(entry.files.joined(separator: "\n"))
    }
}

import Foundation

struct NotesFolder: Decodable, Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let account: String

    /// "All iCloud": every note of the account, always on top (spec J-14).
    var isAll: Bool { id.hasPrefix("all:") }
}

struct NoteSummary: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    /// Milliseconds since 1970.
    let modified: Double

    var modifiedDate: Date { Date(timeIntervalSince1970: modified / 1000) }
    var title: String { name.isEmpty ? "Untitled note" : name }
}

struct NoteDetail: Decodable, Equatable, Sendable {
    let id: String
    let name: String
    let modified: Double
    let locked: Bool
    let attachments: Int
    let body: String
    let text: String
    /// The folder it is in; the trash's name when deleted in Notes (spec J-15).
    var folder: String?
}

/// The note changed last, in any folder but the trash (spec PV-19).
struct LatestNote: Decodable, Equatable, Sendable {
    let folder: String
    let name: String
    let text: String
    let modified: Double
}

struct NoteSaveResult: Decodable, Equatable, Sendable {
    let conflict: Bool
    let modified: Double
    let name: String?
}

enum NotesBridgeError: Error, Equatable, CustomStringConvertible {
    /// Automation permission for Notes is missing.
    case notAuthorized
    case failed(String)

    var description: String {
        switch self {
        case .notAuthorized: "Not allowed to control Notes"
        case .failed(let message): message
        }
    }

    /// Classifies an `osascript` error output.
    static func from(stderr: String) -> NotesBridgeError {
        let lowered = stderr.lowercased()
        if lowered.contains("-1743") || lowered.contains("not authorized") || lowered.contains("not allowed") {
            return .notAuthorized
        }
        let message = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
        return .failed(message.isEmpty ? "Unknown error" : String(message.prefix(300)))
    }
}

/// Talks to Apple Notes through JavaScript for Automation (`osascript`). Calls run one at a
/// time on a background queue.
struct NotesBridge: Sendable {
    private static let queue = DispatchQueue(label: "Wingmate.NotesBridge")
    /// Localized names of the trash folder, which is not offered for editing.
    static let trashFolderNames: Set<String> = ["Recently Deleted", "Nemrég törölt"]

    func folders() async throws -> [NotesFolder] {
        try await run(Scripts.folders, [], as: [NotesFolder].self)
            .filter { !Self.trashFolderNames.contains($0.name) }
    }

    func notes(inFolder folderID: String) async throws -> [NoteSummary] {
        try await run(Scripts.notes, [folderID] + Array(Self.trashFolderNames), as: [NoteSummary].self)
            .sorted { $0.modified > $1.modified }
    }

    /// The ones of these notes that are in Notes, outside its trash (spec J-35).
    func summaries(of ids: [String]) async throws -> [NoteSummary] {
        try await run(Scripts.summaries, [Self.trashFolderNames.joined(separator: "\n")] + ids, as: [NoteSummary].self)
    }

    func latest() async throws -> LatestNote? {
        try await run(Scripts.latest, Array(Self.trashFolderNames), as: LatestNote?.self)
    }

    func note(_ id: String) async throws -> NoteDetail {
        try await run(Scripts.note, [id], as: NoteDetail.self)
    }

    /// Replaces the note's body unless it changed in Notes since `expectedModified`.
    func save(_ id: String, html: String, expectedModified: Double?) async throws -> NoteSaveResult {
        let expected = expectedModified.map { String(Int64($0)) } ?? ""
        return try await run(Scripts.save, [id, html, expected], as: NoteSaveResult.self)
    }

    func create(inFolder folderID: String, html: String) async throws -> NoteSummary {
        try await run(Scripts.create, [folderID, html], as: NoteSummary.self)
    }

    /// Moves the note to Recently Deleted unless it has anything but its title (spec J-26).
    func deleteIfEmpty(_ id: String) async throws -> Bool {
        try await run(Scripts.deleteIfEmpty, [id], as: Bool.self)
    }

    func show(_ id: String) async throws {
        _ = try await run(Scripts.show, [id], as: Bool.self)
    }

    // MARK: - Running scripts

    private func run<Value: Decodable & Sendable>(_ script: String, _ arguments: [String], as type: Value.Type) async throws -> Value {
        try await onQueue {
            let output = try Self.runSync(script: script, arguments: arguments)
            return try JSONDecoder().decode(Value.self, from: output)
        }
    }

    func onQueue<Value: Sendable>(_ work: @escaping @Sendable () throws -> Value) async throws -> Value {
        try await withCheckedThrowingContinuation { continuation in
            Self.queue.async {
                do {
                    continuation.resume(returning: try work())
                } catch let error as NotesBridgeError {
                    continuation.resume(throwing: error)
                } catch {
                    continuation.resume(throwing: NotesBridgeError.failed("Invalid response: \(error)"))
                }
            }
        }
    }

    private static func runSync(script: String, arguments: [String]) throws -> Data {
        guard let result = AppleScriptRunner.osascript(script, javaScript: true, arguments: arguments, timeout: 30) else {
            throw NotesBridgeError.failed("osascript could not start")
        }
        guard !result.timedOut else { throw NotesBridgeError.failed("Notes did not answer in time") }
        guard result.status == 0 else {
            throw NotesBridgeError.from(stderr: String(bytes: result.errors, encoding: .utf8) ?? "")
        }
        return result.output
    }
}

/// JavaScript for Automation scripts; each returns JSON on stdout.
enum Scripts {
    static let folders = """
    function run(argv) {
      const Notes = Application('Notes');
      const out = [];
      Notes.accounts().forEach(function (account) {
        const accountName = account.name();
        const ids = account.folders.id();
        const names = account.folders.name();
        out.push({ id: 'all:' + accountName, name: 'All ' + accountName, account: accountName });
        for (let i = 0; i < ids.length; i++) out.push({ id: ids[i], name: names[i], account: accountName });
      });
      return JSON.stringify(out);
    }
    """

    static let notes = """
    function run(argv) {
      const Notes = Application('Notes');
      const out = [];
      const add = function (folder) {
        const ids = folder.notes.id();
        const names = folder.notes.name();
        const dates = folder.notes.modificationDate();
        for (let i = 0; i < ids.length; i++) out.push({ id: ids[i], name: names[i], modified: dates[i].getTime() });
      };
      if (argv[0].indexOf('all:') === 0) {
        // Every note of the account but the trash's, newest first, like All iCloud in Notes.
        const trash = argv.slice(1);
        Notes.accounts.byName(argv[0].slice(4)).folders().forEach(function (folder) {
          if (trash.indexOf(folder.name()) < 0) add(folder);
        });
        out.sort(function (a, b) { return b.modified - a.modified; });
      } else {
        add(Notes.folders.byId(argv[0]));
      }
      return JSON.stringify(out);
    }
    """

    static let summaries = """
    function run(argv) {
      const Notes = Application('Notes');
      // Fails here without permission; below, a failure only means that one note is gone.
      Notes.accounts.id();
      const trash = argv[0].split('\\n');
      const out = [];
      argv.slice(1).forEach(function (id) {
        try {
          const note = Notes.notes.byId(id);
          if (trash.indexOf(note.container().name()) >= 0) return;
          out.push({ id: id, name: note.name(), modified: note.modificationDate().getTime() });
        } catch (error) {}
      });
      return JSON.stringify(out);
    }
    """

    static let note = """
    function run(argv) {
      const note = Application('Notes').notes.byId(argv[0]);
      const locked = note.passwordProtected();
      return JSON.stringify({
        id: note.id(),
        name: note.name(),
        modified: note.modificationDate().getTime(),
        locked: locked,
        attachments: locked ? 0 : note.attachments.length,
        body: locked ? '' : note.body(),
        text: locked ? '' : note.plaintext(),
        folder: note.container().name()
      });
    }
    """

    static let save = """
    function run(argv) {
      const note = Application('Notes').notes.byId(argv[0]);
      const current = note.modificationDate().getTime();
      if (argv[2] !== '' && Math.abs(current - Number(argv[2])) > 1500) {
        return JSON.stringify({ conflict: true, modified: current, name: note.name() });
      }
      note.body = argv[1];
      return JSON.stringify({ conflict: false, modified: note.modificationDate().getTime(), name: note.name() });
    }
    """

    static let create = """
    function run(argv) {
      const Notes = Application('Notes');
      const note = Notes.Note({ body: argv[1] });
      // In All <account>: the account's default folder, as Notes does.
      const folder = argv[0].indexOf('all:') === 0
        ? Notes.accounts.byName(argv[0].slice(4)).defaultFolder()
        : Notes.folders.byId(argv[0]);
      folder.notes.push(note);
      return JSON.stringify({ id: note.id(), name: note.name(), modified: note.modificationDate().getTime() });
    }
    """

    static let deleteIfEmpty = """
    function run(argv) {
      const Notes = Application('Notes');
      const note = Notes.notes.byId(argv[0]);
      const isEmpty = !note.passwordProtected() && note.attachments.length === 0
        && note.plaintext().trim().split('\\n').length <= 1;
      if (isEmpty) Notes.delete(note);
      return JSON.stringify(isEmpty);
    }
    """

    static let show = """
    function run(argv) {
      const Notes = Application('Notes');
      Notes.show(Notes.notes.byId(argv[0]));
      Notes.activate();
      return 'true';
    }
    """

    /// The newest note of every folder but the ones named in argv; its text cut short.
    static let latest = """
    function run(argv) {
      const Notes = Application('Notes');
      let best = null;
      let bestDate = 0;
      Notes.accounts().forEach(function (account) {
        account.folders().forEach(function (folder) {
          const name = folder.name();
          if (argv.indexOf(name) >= 0) return;
          const dates = folder.notes.modificationDate();
          for (let i = 0; i < dates.length; i++) {
            const time = dates[i].getTime();
            if (time > bestDate) { bestDate = time; best = { folder: folder, index: i, name: name }; }
          }
        });
      });
      if (best === null) return JSON.stringify(null);
      const note = best.folder.notes[best.index];
      const locked = note.passwordProtected();
      return JSON.stringify({
        folder: best.name,
        name: note.name(),
        modified: bestDate,
        text: locked ? '' : note.plaintext().slice(0, 600)
      });
    }
    """

    static let all = [folders, notes, note, save, create, deleteIfEmpty, show, latest, summaries]
}

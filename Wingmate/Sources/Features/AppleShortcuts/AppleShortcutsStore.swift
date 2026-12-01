import AppKit
import Observation

/// One shortcut of the Shortcuts app (spec AK-1).
struct AppleShortcut: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
}

/// A shortcut's run, shown on its tile (spec AK-2).
enum ShortcutRunState: Equatable, Sendable {
    case running
    case done
    case failed(String)
}

/// What the last run handed back (spec AK-9): text in the strip, a file in the Tray.
struct ShortcutOutput: Equatable, Sendable {
    let name: String
    var text: String?
    var file: URL?
}

/// The Shortcuts app's shortcuts, listed and run with the `shortcuts` tool (spec AK-1…AK-12).
@MainActor
@Observable
final class AppleShortcutsStore {
    static let shared = AppleShortcutsStore()

    /// The tile shows a done tick this long (spec AK-2).
    static let doneStays: Duration = .seconds(3)
    /// A shortcut that runs longer is stopped (spec AK-2).
    nonisolated static let runLimit: TimeInterval = 300
    /// While the module shows, the list is read again this often (spec AK-1).
    static let refreshInterval: Duration = .seconds(60)
    static let recentCount = 4

    private(set) var shortcuts: [AppleShortcut] = []
    private(set) var folders: [String] = []
    private(set) var folderMembers: [String: Set<String>] = [:]
    private(set) var isLoaded = false
    private(set) var states: [String: ShortcutRunState] = [:]
    private(set) var lastRuns: [String: Date]
    private(set) var pinned: [String]
    private(set) var hidden: Set<String>
    /// The one shortcut put among the Tools (spec AK-13); kept with its name, so the tile shows
    /// it before the list is read.
    private(set) var toolsShortcut: AppleShortcut?
    /// The one shortcut the Home's Shortcuts tile shows instead of the pinned and recent ones (spec AK-14).
    private(set) var tileShortcut: AppleShortcut?
    var output: ShortcutOutput?
    /// The hidden ones in place of the others, to show them again (spec AK-8).
    var showsHidden = false
    /// The folder picked in the header; "" is All (spec AK-5).
    var folder: String {
        didSet { defaults.set(folder, forKey: Keys.folder) }
    }

    /// A file a shortcut handed back goes into the Tray (spec AK-9); set at launch.
    @ObservationIgnored var keepFile: (URL) -> Void = { _ in }
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var loading = false
    /// When the list was last read: the Home tile reads it again when older (spec AK-15).
    @ObservationIgnored private(set) var lastRead = Date.distantPast

    private enum Keys {
        static let pinned = "appleShortcuts.pinned"
        static let hidden = "appleShortcuts.hidden"
        static let lastRuns = "appleShortcuts.lastRuns"
        static let folder = "appleShortcuts.folder"
        static let tools = "appleShortcuts.tools"
        static let tile = "appleShortcuts.tile"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        pinned = defaults.stringArray(forKey: Keys.pinned) ?? []
        hidden = Set(defaults.stringArray(forKey: Keys.hidden) ?? [])
        lastRuns = (defaults.dictionary(forKey: Keys.lastRuns) as? [String: Double] ?? [:])
            .mapValues { Date(timeIntervalSince1970: $0) }
        folder = defaults.string(forKey: Keys.folder) ?? ""
        toolsShortcut = Self.stored(defaults.stringArray(forKey: Keys.tools))
        tileShortcut = Self.stored(defaults.stringArray(forKey: Keys.tile))
    }

    private static func stored(_ pair: [String]?) -> AppleShortcut? {
        guard let pair, pair.count == 2 else { return nil }
        return AppleShortcut(id: pair[0], name: pair[1])
    }

    // MARK: - One shortcut in the Tools and on the Home tile (spec AK-13, AK-14)

    /// Only one: a new one takes the place of the one before; nil takes it out.
    func setToolsShortcut(_ shortcut: AppleShortcut?) {
        toolsShortcut = shortcut
        defaults.set(shortcut.map { [$0.id, $0.name] }, forKey: Keys.tools)
        DiagnosticsLog.append("apple-shortcuts", shortcut == nil ? "tools shortcut removed" : "tools shortcut set")
    }

    func setTileShortcut(_ shortcut: AppleShortcut?) {
        tileShortcut = shortcut
        defaults.set(shortcut.map { [$0.id, $0.name] }, forKey: Keys.tile)
    }

    func isToolsShortcut(_ shortcut: AppleShortcut) -> Bool { toolsShortcut?.id == shortcut.id }

    /// Renamed in the Shortcuts app: the kept name follows; deleted there: it goes (spec AK-13).
    private func followRenames() {
        if let kept = toolsShortcut {
            let now = shortcuts.first { $0.id == kept.id }
            if now?.name != kept.name { setToolsShortcut(now) }
        }
        if let kept = tileShortcut {
            let now = shortcuts.first { $0.id == kept.id }
            if now?.name != kept.name { setTileShortcut(now) }
        }
    }

    /// The Tools' shortcut tile was clicked: it runs (spec AK-13).
    @discardableResult
    func runToolsShortcut() -> Bool {
        guard let toolsShortcut else { return false }
        run(toolsShortcut)
        return true
    }

    // MARK: - Listing

    /// Reads the shortcuts and folders off the main thread (spec AK-1, AK-5).
    func refresh() async {
        guard !loading else { return }
        loading = true
        let list = await Task.detached { Self.load() }.value
        loading = false
        guard let list else {
            isLoaded = true
            return
        }
        shortcuts = list.shortcuts
        folders = list.folders
        folderMembers = list.members
        if !folder.isEmpty, !folders.contains(folder) { folder = "" }
        followRenames()
        lastRead = Date()
        isLoaded = true
    }

    private struct Listing: Sendable {
        let shortcuts: [AppleShortcut]
        let folders: [String]
        let members: [String: Set<String>]
    }

    private nonisolated static func load() -> Listing? {
        guard let all = listed(["list", "--show-identifiers"]) else { return nil }
        let folders = (listed(["list", "--folders"]) ?? "").split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        var members: [String: Set<String>] = [:]
        for folder in folders {
            members[folder] = Set(parse(listed(["list", "--folder-name", folder, "--show-identifiers"]) ?? "").map(\.id))
        }
        return Listing(shortcuts: parse(all), folders: folders, members: members)
    }

    private nonisolated static func listed(_ arguments: [String]) -> String? {
        guard let result = ProcessRunner.run("/usr/bin/shortcuts", arguments, timeout: 15), result.succeeded else { return nil }
        return String(bytes: result.output, encoding: .utf8)
    }

    /// "Name (UUID)" lines, sorted by name; a line without an id keeps its name as the id.
    nonisolated static func parse(_ text: String) -> [AppleShortcut] {
        let shortcuts = text.split(separator: "\n").compactMap { raw -> AppleShortcut? in
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { return nil }
            if line.hasSuffix(")"), let open = line.range(of: " (", options: .backwards) {
                let id = String(line[open.upperBound..<line.index(before: line.endIndex)])
                if id.count == 36, id.allSatisfy({ $0.isHexDigit || $0 == "-" }) {
                    return AppleShortcut(id: id, name: String(line[..<open.lowerBound]))
                }
            }
            return AppleShortcut(id: line, name: line)
        }
        return shortcuts.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    // MARK: - What the grid shows

    /// Pinned first, then by name; the folder and the search narrow it (spec AK-5, AK-6, AK-8).
    func shown(search: String) -> [AppleShortcut] {
        let inFolder = folder.isEmpty ? shortcuts : shortcuts.filter { folderMembers[folder]?.contains($0.id) == true }
        let kept = inFolder.filter { hidden.contains($0.id) == showsHidden && Self.matches($0.name, search) }
        let pins = pinned.compactMap { id in kept.first { $0.id == id } }
        return pins + kept.filter { !pinned.contains($0.id) }
    }

    /// The last run ones, newest first (spec AK-12).
    func recent(limit: Int = AppleShortcutsStore.recentCount) -> [AppleShortcut] {
        shortcuts.filter { lastRuns[$0.id] != nil && !hidden.contains($0.id) }
            .sorted { (lastRuns[$0.id] ?? .distantPast) > (lastRuns[$1.id] ?? .distantPast) }
            .prefix(limit).map(\.self)
    }

    /// The Home tile's shortcuts: the pinned ones, else the last run (spec AK-11).
    /// The list is older than a minute: a new shortcut shows on the Home tile too (spec AK-15).
    var isStale: Bool { Date().timeIntervalSince(lastRead) > 60 }

    func favourites(limit: Int = 4) -> [AppleShortcut] {
        let pins = pinned.compactMap { id in shortcuts.first { $0.id == id } }
        return Array((pins.isEmpty ? recent(limit: limit) : pins).prefix(limit))
    }

    /// Case and accents do not count (spec AK-6).
    nonisolated static func matches(_ name: String, _ search: String) -> Bool {
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return true }
        return name.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }

    func isPinned(_ shortcut: AppleShortcut) -> Bool { pinned.contains(shortcut.id) }
    func isHidden(_ shortcut: AppleShortcut) -> Bool { hidden.contains(shortcut.id) }

    func setPinned(_ shortcut: AppleShortcut, _ pin: Bool) {
        pinned.removeAll { $0 == shortcut.id }
        if pin { pinned.append(shortcut.id) }
        defaults.set(pinned, forKey: Keys.pinned)
    }

    func setHidden(_ shortcut: AppleShortcut, _ hide: Bool) {
        if hide { hidden.insert(shortcut.id) } else { hidden.remove(shortcut.id) }
        defaults.set(hidden.sorted(), forKey: Keys.hidden)
        if hidden.isEmpty { showsHidden = false }
    }

    // MARK: - Running

    /// Runs it in the background; a running one does not start again (spec AK-2, AK-9).
    func run(_ shortcut: AppleShortcut) {
        guard states[shortcut.id] != .running else { return }
        states[shortcut.id] = .running
        DiagnosticsLog.append("apple-shortcuts", "run")
        Task { [weak self] in
            let result = await Task.detached { Self.execute(shortcut) }.value
            self?.finish(shortcut, result)
        }
    }

    private struct RunResult: Sendable {
        let error: String?
        let output: ShortcutOutput?
    }

    private func finish(_ shortcut: AppleShortcut, _ result: RunResult) {
        lastRuns[shortcut.id] = Date()
        defaults.set(lastRuns.mapValues(\.timeIntervalSince1970), forKey: Keys.lastRuns)
        if let error = result.error {
            DiagnosticsLog.append("apple-shortcuts", "run failed")
            states[shortcut.id] = .failed(error)
            return
        }
        states[shortcut.id] = .done
        if let output = result.output {
            if let file = output.file { keepFile(file) }
            self.output = output
        }
        Task { [weak self] in
            try? await Task.sleep(for: Self.doneStays)
            if self?.states[shortcut.id] == .done { self?.states[shortcut.id] = nil }
        }
    }

    private nonisolated static func execute(_ shortcut: AppleShortcut) -> RunResult {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Wingmate Shortcuts", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let out = folder.appendingPathComponent(UUID().uuidString)
        let result = ProcessRunner.run("/usr/bin/shortcuts", ["run", shortcut.id, "-o", out.path], timeout: runLimit)
        defer { try? FileManager.default.removeItem(at: out) }
        guard let result else { return RunResult(error: "Shortcuts could not be started", output: nil) }
        guard result.succeeded else {
            let reason = result.timedOut ? "Stopped after 5 minutes"
                : result.errorText.split(whereSeparator: \.isNewline).first.map(String.init) ?? "Did not run"
            return RunResult(error: reason, output: nil)
        }
        guard let data = try? Data(contentsOf: out), !data.isEmpty else { return RunResult(error: nil, output: nil) }
        switch outputKind(of: data) {
        case .text(let text):
            return RunResult(error: nil, output: text.isEmpty ? nil : ShortcutOutput(name: shortcut.name, text: text))
        case .file(let ext):
            let safe = shortcut.name.replacingOccurrences(of: "/", with: "-")
            let file = folder.appendingPathComponent("\(safe) \(Int(Date().timeIntervalSince1970)).\(ext)")
            guard (try? data.write(to: file)) != nil else { return RunResult(error: nil, output: nil) }
            return RunResult(error: nil, output: ShortcutOutput(name: shortcut.name, file: file))
        }
    }

    enum OutputKind: Equatable, Sendable {
        case text(String)
        case file(String)
    }

    /// Text when it reads as UTF-8 without NULs; else a file named by its first bytes (spec AK-9).
    nonisolated static func outputKind(of data: Data) -> OutputKind {
        let head = [UInt8](data.prefix(8))
        if head.starts(with: [0x89, 0x50, 0x4E, 0x47]) { return .file("png") }
        if head.starts(with: [0xFF, 0xD8, 0xFF]) { return .file("jpg") }
        if head.starts(with: [0x25, 0x50, 0x44, 0x46]) { return .file("pdf") }
        if head.starts(with: [0x50, 0x4B, 0x03, 0x04]) { return .file("zip") }
        if !data.prefix(4096).contains(0), let text = String(data: data, encoding: .utf8) {
            return .text(text.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return .file("data")
    }

    // MARK: - The Shortcuts app

    /// A new shortcut in the Shortcuts app (spec AK-3).
    static func createNew() {
        if let url = URL(string: "shortcuts://create-shortcut") { NSWorkspace.shared.open(url) }
    }

    /// The shortcut opened in the Shortcuts app's editor (spec AK-8).
    static func edit(_ shortcut: AppleShortcut) {
        var components = URLComponents(string: "shortcuts://open-shortcut")
        components?.queryItems = [URLQueryItem(name: "name", value: shortcut.name)]
        if let url = components?.url { NSWorkspace.shared.open(url) }
    }

    /// "just now", "2 min ago", "3 h ago", "4 d ago" (spec AK-12).
    nonisolated static func ago(_ date: Date, now: Date) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(date)))
        switch seconds {
        case ..<60: return "just now"
        case ..<3600: return "\(seconds / 60) min ago"
        case ..<86_400: return "\(seconds / 3600) h ago"
        default: return "\(seconds / 86_400) d ago"
        }
    }
}

/// The Shortcuts module's line in the Wings and the preview (spec AK-1).
enum AppleShortcutsWing {
    @MainActor static func right(_ store: AppleShortcutsStore) -> String {
        let running = store.states.values.filter { $0 == .running }.count
        if running > 0 { return running == 1 ? "1 running" : "\(running) running" }
        guard store.isLoaded else { return "Click or swipe down to open" }
        return store.shortcuts.count == 1 ? "1 shortcut" : "\(store.shortcuts.count) shortcuts"
    }
}

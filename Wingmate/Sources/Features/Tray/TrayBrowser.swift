import AppKit
import Observation

/// What the browser sorts by; folders always come first (spec FT-39).
enum TrayBrowserSort: String, CaseIterable, Sendable {
    case name, date, size, kind, added

    var title: String { self == .added ? "Date Added" : rawValue.capitalized }
}

/// A list column's header clicked once (ascending) or twice (descending); a third click clears it (spec FT-52).
struct TrayColumnSort: Equatable, Sendable {
    let column: TrayBrowserSort
    let ascending: Bool

    /// The sort after one more click on the column.
    static func clicked(_ column: TrayBrowserSort, from current: TrayColumnSort?) -> TrayColumnSort? {
        guard let current, current.column == column else { return TrayColumnSort(column: column, ascending: true) }
        return current.ascending ? TrayColumnSort(column: column, ascending: false) : nil
    }
}

/// One file or folder of a listing, its sort keys read once.
struct TrayBrowserEntry: Sendable, Equatable {
    let url: URL
    var isFolder = false
    var date = Date.distantPast
    var size = 0
    var kind = ""
    var added = Date.distantPast
    /// How deep inside the opened folders of the list it is (spec FT-53).
    var depth = 0
}

/// The Tray's large browser: where it is, back and forward, the files there (spec FT-37…FT-40).
@MainActor
@Observable
final class TrayBrowser {
    static let shared = TrayBrowser()

    /// nil: the Tray's own files; otherwise a folder on disk.
    private(set) var location: URL?
    private(set) var backStack: [URL?] = []
    private(set) var forwardStack: [URL?] = []
    /// The folder's files, or the search's hits.
    private(set) var files: [URL] = []
    /// The list's rows: the files, opened folders' contents under them (spec FT-50, FT-53).
    private(set) var rows: [TrayBrowserEntry] = []
    /// The folders opened in the list (spec FT-53).
    private(set) var expanded: Set<URL> = []
    /// The Tray's own files, listed when no folder is open.
    var trayFiles: [URL] = [] {
        didSet { if location == nil, trayFiles != oldValue { reload() } }
    }
    /// A clicked column header's sort, over the menu's (spec FT-52).
    var columnSort: TrayColumnSort? {
        didSet { if columnSort != oldValue { reload() } }
    }
    /// The list's Name, Size and Kind widths; Date Added takes the rest (spec FT-51).
    var columnWidths: [String: CGFloat] {
        didSet { defaults.set(columnWidths.mapValues(Double.init), forKey: "trayColumnWidths") }
    }
    /// The Finder's favourite folders (spec FT-54).
    var favourites: [Place] = []
    @ObservationIgnored private var followsFinder: NSObjectProtocol?
    var search = "" {
        didSet { if search != oldValue { reload() } }
    }
    var sort: TrayBrowserSort {
        didSet { defaults.set(sort.rawValue, forKey: "trayBrowserSort"); reload() }
    }
    var showsList: Bool {
        didSet { defaults.set(showsList, forKey: "trayBrowserList") }
    }
    /// The browser instead of the small Tray; kept (spec FT-36).
    var isLarge: Bool {
        didSet { defaults.set(isLarge, forKey: "trayLarge") }
    }
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let watcher = FolderWatcher()
    @ObservationIgnored private var listing: Task<[TrayBrowserEntry], Never>?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        sort = defaults.string(forKey: "trayBrowserSort").flatMap(TrayBrowserSort.init) ?? .name
        showsList = defaults.bool(forKey: "trayBrowserList")
        isLarge = defaults.bool(forKey: "trayLarge")
        columnWidths = (defaults.dictionary(forKey: "trayColumnWidths") as? [String: Double] ?? [:]).mapValues { CGFloat($0) }
    }

    struct Place: Hashable {
        let title: String
        let symbol: String
        let url: URL
    }

    // MARK: - Going places (spec FT-38)

    func go(to url: URL?) {
        guard url?.standardizedFileURL != location?.standardizedFileURL else { return }
        backStack.append(location)
        forwardStack = []
        show(url)
    }

    func goBack() {
        guard let previous = backStack.popLast() else { return }
        forwardStack.append(location)
        show(previous)
    }

    func goForward() {
        guard let next = forwardStack.popLast() else { return }
        backStack.append(location)
        show(next)
    }

    func goUp() {
        guard let location, location.path != "/" else { return }
        go(to: location.deletingLastPathComponent())
    }

    /// The folder is looked at again when the browser appears.
    func appeared() {
        if followsFinder == nil {
            followsFinder = NotificationCenter.default.addObserver(forName: FinderFavourites.changed, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { TrayBrowser.shared.refreshFavourites() }
            }
        }
        refreshFavourites()
        watcher.watch(location, renew: true) { [weak self] in self?.reload() }
        reload()
    }

    private func show(_ url: URL?) {
        location = url
        files = []
        rows = []
        expanded = []
        if search.isEmpty { reload() } else { search = "" }
        watcher.watch(url) { [weak self] in self?.reload() }
    }

    /// Opens or closes a folder in the list (spec FT-53).
    func toggle(_ folder: URL) {
        let key = folder.standardizedFileURL
        if expanded.remove(key) == nil { expanded.insert(key) }
        reload()
    }

    func reload() {
        listing?.cancel()
        let folder = location
        let query = search.trimmingCharacters(in: .whitespaces)
        let sort = columnSort?.column ?? sort
        let ascending = columnSort?.ascending
        let (expanded, tray) = (expanded, trayFiles)
        let task = Task.detached(priority: .userInitiated) {
            let top: [TrayBrowserEntry]
            if let folder {
                top = TrayBrowser.sorted(TrayBrowser.entries(in: folder, matching: query), by: sort, ascending: ascending)
            } else {
                // The Tray keeps its own order until a column is clicked (spec FT-52).
                let found = query.isEmpty ? tray : tray.filter { $0.lastPathComponent.localizedCaseInsensitiveContains(query) }
                let hits = found.map(TrayBrowser.entry)
                top = ascending == nil ? hits : TrayBrowser.sorted(hits, by: sort, ascending: ascending)
            }
            return TrayBrowser.tree(top, expanded: expanded, sort: sort, ascending: ascending)
        }
        listing = task
        Task { [weak self] in
            let found = await task.value
            guard !task.isCancelled, let self, self.location == folder else { return }
            if self.rows != found { self.rows = found }
            let files = folder == nil ? [] : found.filter { $0.depth == 0 }.map(\.url)
            if self.files != files { self.files = files }
        }
    }

    /// The opened folders' contents under them, one level deeper each (spec FT-53).
    /// shortcut: opened sub-folders are not watched; they refresh with the listed folder or on a click.
    nonisolated static func tree(
        _ list: [TrayBrowserEntry], depth: Int = 0, expanded: Set<URL>, sort: TrayBrowserSort, ascending: Bool?
    ) -> [TrayBrowserEntry] {
        list.flatMap { entry -> [TrayBrowserEntry] in
            var entry = entry
            entry.depth = depth
            guard entry.isFolder, depth < 10, expanded.contains(entry.url.standardizedFileURL) else { return [entry] }
            let inside = sorted(entries(in: entry.url, matching: ""), by: sort, ascending: ascending)
            return [entry] + tree(inside, depth: depth + 1, expanded: expanded, sort: sort, ascending: ascending)
        }
    }

    // MARK: - Files (spec FT-39, FT-40)

    nonisolated private static let keys: [URLResourceKey] = [
        .isDirectoryKey, .isPackageKey, .contentModificationDateKey, .fileSizeKey, .localizedTypeDescriptionKey, .addedToDirectoryDateKey
    ]
    nonisolated static let searchLimit = 500
    /// A huge folder shows its first files only.
    nonisolated static let listLimit = 3000

    /// The folder's files, or with a query the names that hold it, sub-folders too.
    nonisolated static func entries(in folder: URL, matching query: String) -> [TrayBrowserEntry] {
        let manager = FileManager.default
        guard !query.isEmpty else {
            let found = (try? manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]))
                ?? (folder.standardizedFileURL == trash.standardizedFileURL ? trashThroughFinder() : [])
            return found.prefix(listLimit).map(entry)
        }
        guard let walker = manager.enumerator(
            at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return [] }
        var hits: [TrayBrowserEntry] = []
        while let url = walker.nextObject() as? URL, hits.count < searchLimit, !Task.isCancelled {
            if url.lastPathComponent.localizedCaseInsensitiveContains(query) { hits.append(entry(url)) }
        }
        return hits
    }

    /// The Trash is closed to apps without Full Disk Access; the Finder lists it instead (spec FT-55).
    nonisolated private static func trashThroughFinder() -> [URL] {
        let script = """
        set found to ""
        tell application "Finder" to set theItems to every item of trash
        repeat with anItem in theItems
            set found to found & POSIX path of (anItem as alias) & linefeed
        end repeat
        return found
        """
        guard let result = AppleScriptRunner.osascript(script, timeout: 10), result.succeeded else { return [] }
        return (String(bytes: result.output, encoding: .utf8) ?? "").split(separator: "\n").map { URL(fileURLWithPath: String($0)) }
    }

    nonisolated static func entry(_ url: URL) -> TrayBrowserEntry {
        let values = try? url.resourceValues(forKeys: Set(keys))
        // An app is a file here: it opens, it does not fold out (spec FT-53).
        return TrayBrowserEntry(
            url: url, isFolder: values.map { $0.isDirectory == true && $0.isPackage != true } ?? url.hasDirectoryPath,
            date: values?.contentModificationDate ?? .distantPast, size: values?.fileSize ?? 0,
            kind: values?.localizedTypeDescription ?? "", added: values?.addedToDirectoryDate ?? .distantPast
        )
    }

    /// Folders first; by default names A to Z, the newest, the largest, or by kind then name. A
    /// clicked column gives the way: ascending is A to Z, smallest, oldest (spec FT-52).
    nonisolated static func sorted(_ entries: [TrayBrowserEntry], by sort: TrayBrowserSort, ascending: Bool? = nil) -> [TrayBrowserEntry] {
        let ascending = ascending ?? (sort == .name || sort == .kind)
        return entries.sorted { lhs, rhs in
            if lhs.isFolder != rhs.isFolder { return lhs.isFolder }
            let name = lhs.url.lastPathComponent.localizedStandardCompare(rhs.url.lastPathComponent)
            let order: ComparisonResult = switch sort {
            case .name: name
            case .date: compare(lhs.date, rhs.date)
            case .added: compare(lhs.added, rhs.added)
            case .size: compare(lhs.size, rhs.size)
            case .kind: lhs.kind.localizedStandardCompare(rhs.kind)
            }
            guard order != .orderedSame else { return name == .orderedAscending }
            return (order == .orderedAscending) == ascending
        }
    }

    nonisolated private static func compare<T: Comparable>(_ lhs: T, _ rhs: T) -> ComparisonResult {
        lhs < rhs ? .orderedAscending : lhs > rhs ? .orderedDescending : .orderedSame
    }

    /// The path from the top down to the folder, without / and /Users (spec FT-38).
    nonisolated static func crumbs(of url: URL) -> [URL] {
        var chain: [URL] = []
        var current = url.standardizedFileURL
        while current.path != "/" {
            chain.insert(current, at: 0)
            current = current.deletingLastPathComponent().standardizedFileURL
        }
        return chain.filter { $0.path != "/Users" }
    }

    // MARK: - Changes (spec FT-41)

    /// Files dropped on the folder: copied, or moved with Option.
    func put(_ urls: [URL], move: Bool) {
        guard let target = location else { return }
        for url in urls where url.deletingLastPathComponent().standardizedFileURL != target.standardizedFileURL {
            let destination = TrayStore.freeName(for: url.lastPathComponent, in: target)
            if move {
                try? FileManager.default.moveItem(at: url, to: destination)
            } else {
                try? FileManager.default.copyItem(at: url, to: destination)
            }
        }
        reload()
    }

    /// A new folder, its name typed at once; `urls` move into it (spec FT-73).
    func newFolder(with urls: [URL] = [], actions: TrayFileActions) {
        guard let target = location else { return }
        let folder = TrayStore.freeName(for: "untitled folder", in: target)
        guard (try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)) != nil else { return }
        let stayed = urls.filter { url in
            (try? FileManager.default.moveItem(at: url, to: TrayStore.freeName(for: url.lastPathComponent, in: folder))) == nil
        }
        reload()
        guard stayed.isEmpty else {
            // Only an empty folder goes again.
            if stayed.count == urls.count { try? FileManager.default.removeItem(at: folder) }
            return actions.report("Some files could not be moved to the new folder")
        }
        actions.startRenaming(folder)
    }
}

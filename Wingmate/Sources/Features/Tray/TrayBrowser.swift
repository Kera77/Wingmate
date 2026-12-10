import AppKit
import Observation

/// What the browser sorts by; folders always come first (spec FT-39).
enum TrayBrowserSort: String, CaseIterable, Sendable {
    case name, date, size, kind

    var title: String { rawValue.capitalized }
}

/// One file or folder of a listing, its sort keys read once.
struct TrayBrowserEntry: Sendable, Equatable {
    let url: URL
    var isFolder = false
    var date = Date.distantPast
    var size = 0
    var kind = ""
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
    @ObservationIgnored private var listing: Task<[URL], Never>?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        sort = defaults.string(forKey: "trayBrowserSort").flatMap(TrayBrowserSort.init) ?? .name
        showsList = defaults.bool(forKey: "trayBrowserList")
        isLarge = defaults.bool(forKey: "trayLarge")
    }

    struct Place: Hashable {
        let title: String
        let symbol: String
        let url: URL
    }

    /// The fixed places under the folders (spec FT-37).
    static var favourites: [Place] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let iCloud = home.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs")
        var places = [
            Place(title: "Desktop", symbol: "menubar.dock.rectangle", url: home.appendingPathComponent("Desktop")),
            Place(title: "Documents", symbol: "doc", url: home.appendingPathComponent("Documents")),
            Place(title: "Downloads", symbol: "arrow.down.circle", url: home.appendingPathComponent("Downloads")),
            Place(title: "Home", symbol: "house", url: home)
        ]
        if FileManager.default.fileExists(atPath: iCloud.path) {
            places.append(Place(title: "iCloud Drive", symbol: "icloud", url: iCloud))
        }
        return places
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
        watcher.watch(location, renew: true) { [weak self] in self?.reload() }
        reload()
    }

    private func show(_ url: URL?) {
        location = url
        files = []
        if search.isEmpty { reload() } else { search = "" }
        watcher.watch(url) { [weak self] in self?.reload() }
    }

    func reload() {
        listing?.cancel()
        guard let folder = location else { return files = [] }
        let query = search.trimmingCharacters(in: .whitespaces)
        let sort = sort
        let task = Task.detached(priority: .userInitiated) {
            TrayBrowser.sorted(TrayBrowser.entries(in: folder, matching: query), by: sort).map(\.url)
        }
        listing = task
        Task { [weak self] in
            let found = await task.value
            guard !task.isCancelled, let self, self.location == folder else { return }
            if self.files != found { self.files = found }
        }
    }

    // MARK: - Files (spec FT-39, FT-40)

    nonisolated private static let keys: [URLResourceKey] = [
        .isDirectoryKey, .contentModificationDateKey, .fileSizeKey, .localizedTypeDescriptionKey
    ]
    nonisolated static let searchLimit = 500
    /// A huge folder shows its first files only.
    nonisolated static let listLimit = 3000

    /// The folder's files, or with a query the names that hold it, sub-folders too.
    nonisolated static func entries(in folder: URL, matching query: String) -> [TrayBrowserEntry] {
        let manager = FileManager.default
        guard !query.isEmpty else {
            let found = (try? manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])) ?? []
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

    nonisolated private static func entry(_ url: URL) -> TrayBrowserEntry {
        let values = try? url.resourceValues(forKeys: Set(keys))
        return TrayBrowserEntry(
            url: url, isFolder: values?.isDirectory ?? false, date: values?.contentModificationDate ?? .distantPast,
            size: values?.fileSize ?? 0, kind: values?.localizedTypeDescription ?? ""
        )
    }

    /// Folders first; names A to Z, the newest, the largest, or by kind then name.
    nonisolated static func sorted(_ entries: [TrayBrowserEntry], by sort: TrayBrowserSort) -> [TrayBrowserEntry] {
        entries.sorted { lhs, rhs in
            if lhs.isFolder != rhs.isFolder { return lhs.isFolder }
            let byName = lhs.url.lastPathComponent.localizedStandardCompare(rhs.url.lastPathComponent) == .orderedAscending
            switch sort {
            case .name: return byName
            case .date: return lhs.date == rhs.date ? byName : lhs.date > rhs.date
            case .size: return lhs.size == rhs.size ? byName : lhs.size > rhs.size
            case .kind: return lhs.kind == rhs.kind ? byName : lhs.kind.localizedStandardCompare(rhs.kind) == .orderedAscending
            }
        }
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

    /// A new folder, its name typed at once.
    func newFolder(actions: TrayFileActions) {
        guard let target = location else { return }
        let folder = TrayStore.freeName(for: "untitled folder", in: target)
        guard (try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)) != nil else { return }
        reload()
        actions.startRenaming(folder)
    }

    func moveToTrash(_ url: URL) {
        NSWorkspace.shared.recycle([url]) { [weak self] _, _ in
            Task { @MainActor in self?.reload() }
        }
    }
}

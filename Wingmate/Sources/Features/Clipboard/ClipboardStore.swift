import AppKit
import Observation

/// The clipboard history and the saved items, kept on disk (spec CB-1…CB-7).
@MainActor
@Observable
final class ClipboardStore {
    private(set) var history: [ClipItem] = []
    private(set) var saved: [ClipItem] = []
    /// A copied code the smart opening points at, for 2 minutes (spec SO-5).
    private(set) var highlighted: UUID?
    @ObservationIgnored private var highlightTask: Task<Void, Never>?

    /// How many copies are kept.
    var limit: Int {
        didSet {
            // Typed numbers outside the range are brought back into it.
            guard Self.limitRange.contains(limit) else {
                limit = min(max(limit, Self.limitRange.lowerBound), Self.limitRange.upperBound)
                return
            }
            defaults.set(limit, forKey: Keys.limit)
            history = Array(history.prefix(limit))
            persist()
        }
    }

    /// How long the modifier is held before the items show (spec CB-3b); a shorter press pastes
    /// the newest one.
    var showDelay: Double {
        didSet { defaults.set(showDelay, forKey: Keys.showDelay) }
    }

    static let showDelayRange: ClosedRange<Double> = 0.05...0.5

    var historyShortcut: KeyShortcut? {
        didSet { defaults.set(historyShortcut.flatMap { try? JSONEncoder().encode($0) }, forKey: Keys.historyShortcut) }
    }

    var savedShortcut: KeyShortcut? {
        didSet { defaults.set(savedShortcut.flatMap { try? JSONEncoder().encode($0) }, forKey: Keys.savedShortcut) }
    }

    /// Apps whose copies are not kept (bundle identifiers).
    private(set) var excludedApps: [String] {
        didSet { defaults.set(excludedApps, forKey: Keys.excluded) }
    }

    static let limitRange = 5...100

    /// Clean links as they are copied (spec CB-13); off by default.
    var cleansLinks: Bool {
        didSet { defaults.set(cleansLinks, forKey: Keys.cleansLinks) }
    }

    /// Sites where a copy brings the page's link along (spec CB-19); empty: off.
    var pageLinkSites: [String] {
        didSet { defaults.set(pageLinkSites, forKey: Keys.pageLinkSites) }
    }
    @ObservationIgnored private var pageLinks = PageLink.Tracker()

    /// The user's link cleaning rules, as a difference to the built-in ones (spec CB-15).
    var linkRules: LinkCleaner.Rules {
        didSet {
            defaults.set(LinkCleaner.stored(linkRules.added), forKey: Keys.linkAdded)
            defaults.set(LinkCleaner.stored(linkRules.disabled), forKey: Keys.linkDisabled)
            defaults.set(linkRules.disabledSites.sorted(), forKey: Keys.linkDisabledSites)
        }
    }

    private enum Keys {
        static let limit = "clipboardLimit"
        static let historyShortcut = "clipboardShortcut"
        static let savedShortcut = "clipboardSavedShortcut"
        static let excluded = "clipboardExcludedApps"
        static let showDelay = "clipboardShowDelay"
        static let cleansLinks = "clipboardCleansLinks"
        static let linkAdded = "clipboardLinkRulesAdded"
        static let linkDisabled = "clipboardLinkRulesDisabled"
        static let linkDisabledSites = "clipboardLinkRulesDisabledSites"
        static let pageLinkSites = "clipboardPageLinkSites"
    }

    private let defaults: UserDefaults
    private let folder: URL
    @ObservationIgnored private var lastCount = NSPasteboard.general.changeCount
    @ObservationIgnored private var timer: Poller?

    init(defaults: UserDefaults = .standard, folder: URL? = nil) {
        self.defaults = defaults
        showDelay = defaults.object(forKey: Keys.showDelay) as? Double ?? 0.12
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        // The Dev build beside the installed one: each removes images its own history lacks (spec CB-24).
        self.folder = folder ?? support.appendingPathComponent(AppInfo.isDevBuild ? "Wingmate Dev/Clipboard" : "Wingmate/Clipboard")
        limit = min(max(defaults.object(forKey: Keys.limit) as? Int ?? 25, Self.limitRange.lowerBound), Self.limitRange.upperBound)
        historyShortcut = Self.shortcut(defaults, Keys.historyShortcut) ?? KeyShortcut.optionV
        savedShortcut = Self.shortcut(defaults, Keys.savedShortcut) ?? KeyShortcut.optionShiftV
        excludedApps = defaults.stringArray(forKey: Keys.excluded) ?? []
        cleansLinks = defaults.bool(forKey: Keys.cleansLinks)
        pageLinkSites = defaults.stringArray(forKey: Keys.pageLinkSites) ?? []
        linkRules = LinkCleaner.Rules(
            added: LinkCleaner.tokens(defaults.string(forKey: Keys.linkAdded)),
            disabled: LinkCleaner.tokens(defaults.string(forKey: Keys.linkDisabled)),
            disabledSites: Set(defaults.stringArray(forKey: Keys.linkDisabledSites) ?? [])
        )
        load()
    }

    private static func shortcut(_ defaults: UserDefaults, _ key: String) -> KeyShortcut? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(KeyShortcut.self, from: $0) }
    }

    func items(in tab: ClipboardTab) -> [ClipItem] {
        tab == .history ? history : saved
    }

    // MARK: - Watching the pasteboard

    /// Outlines the newest history item with this text (polling the copy first, so it is there).
    func highlight(_ text: String) {
        poll()
        let wanted = text.trimmingCharacters(in: .whitespacesAndNewlines)
        highlighted = history.first { $0.kind == .text && $0.text.trimmingCharacters(in: .whitespacesAndNewlines) == wanted }?.id
        highlightTask?.cancel()
        highlightTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(SmartOpening.clipboardWindow))
            guard !Task.isCancelled else { return }
            self?.highlighted = nil
        }
    }

    func start() {
        guard timer == nil else { return }
        // Always on (spec CB-1); cheap and quick to answer, so not slowed on battery, only paused (spec RF-9).
        self.timer = Poller.start(every: 0.75, scalesWithPower: false) { [weak self] in self?.poll() }
    }

    private func poll() {
        // The same tick notes copies for the smart opening (spec SO-2).
        ClipboardWatcher.shared.poll()
        let board = NSPasteboard.general
        guard board.changeCount != lastCount else { return }
        lastCount = board.changeCount
        let types = board.types?.map(\.rawValue) ?? []
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
        guard !ClipboardRules.isSkipped(types: types), !excludedApps.contains(front) else { return }
        if var text = board.string(forType: .string), !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           board.types?.contains(.fileURL) != true {
            if cleansLinks, LinkCleaner.canRewrite(types: types),
               let cleaned = LinkCleaner.clean(text, rules: linkRules), !cleaned.removed.isEmpty {
                writeLink(cleaned.url)
                DiagnosticsLog.append("clipboard", "link cleaned: \(cleaned.removed.count) parameters")
                text = cleaned.url
            }
            let item = ClipItem(kind: .text, text: text)
            history = ClipboardRules.adding(item, to: history, limit: limit)
            addPageLink(after: item, browser: front)
        } else if let image = NSImage(pasteboard: board), let item = storeImage(image) {
            // E.g. a screenshot tool's capture (spec CB-5).
            history = ClipboardRules.adding(item, to: history, limit: limit)
            addPageLink(after: item, browser: front)
        } else {
            return
        }
        removeUnusedImages()
        persist()
    }

    /// A copy in a browser on a listed site brings the page's link in under it, once per page
    /// (spec CB-17…CB-20).
    private func addPageLink(after item: ClipItem, browser: String) {
        guard !pageLinkSites.isEmpty, BrowserTabBadges.scriptable[browser.lowercased()] != nil else { return }
        Task { [weak self] in
            let address = await PageLink.frontTabAddress(bundleID: browser)
            guard let self, let address, let link = pageLinks.link(
                for: address, copied: item, sites: pageLinkSites, rules: cleansLinks ? linkRules : nil
            ) else { return }
            history = PageLink.adding(link, after: item.id, to: history, limit: limit)
            persist()
            DiagnosticsLog.append("clipboard", "page link added")
        }
    }

    private func storeImage(_ image: NSImage) -> ClipItem? {
        guard let tiff = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]), png.count < 20_000_000
        else { return nil }
        let name = UUID().uuidString + ".png"
        try? FileManager.default.createDirectory(at: imagesFolder, withIntermediateDirectories: true)
        guard (try? png.write(to: imagesFolder.appendingPathComponent(name))) != nil else { return nil }
        return ClipItem(kind: .image, text: "Image \(bitmap.pixelsWide)×\(bitmap.pixelsHigh)", imageFile: name)
    }

    func image(of item: ClipItem) -> NSImage? {
        item.imageFile.flatMap { NSImage(contentsOf: imagesFolder.appendingPathComponent($0)) }
    }

    // MARK: - Pasting (spec CB-3)

    /// Puts the item on the pasteboard and pastes it into the app in front with ⌘V.
    func paste(_ item: ClipItem) {
        copy(item)
        SyntheticInput.paste()
    }

    /// Puts the item on the pasteboard; it comes first in the history again (spec PV-22).
    func copy(_ item: ClipItem) {
        let board = NSPasteboard.general
        board.clearContents()
        if item.kind == .image, let image = image(of: item) {
            board.writeObjects([image])
        } else {
            board.setString(item.text, forType: .string)
        }
        lastCount = board.changeCount
        // The pasted copy comes first again, as in Flycut.
        if history.contains(where: { $0.id == item.id }) {
            history = [item] + history.filter { $0.id != item.id }
            persist()
        }
    }

    // MARK: - Editing (spec CB-4)

    func toggleSaved(_ item: ClipItem) {
        if let index = saved.firstIndex(where: { $0.id == item.id || ($0.kind == .text && $0.text == item.text && item.kind == .text) }) {
            saved.remove(at: index)
        } else {
            saved.insert(item, at: 0)
        }
        persist()
    }

    func isSaved(_ item: ClipItem) -> Bool {
        saved.contains { $0.id == item.id || ($0.kind == .text && item.kind == .text && $0.text == item.text) }
    }

    /// Names a saved item; an empty name removes it (spec CB-10).
    func rename(_ id: ClipItem.ID, to name: String) {
        guard let index = saved.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        saved[index].name = trimmed.isEmpty ? nil : trimmed
        persist()
    }

    /// Moves a saved item to `index`, as it is dragged (spec CB-8).
    func moveSaved(_ id: ClipItem.ID, to index: Int) {
        guard let from = saved.firstIndex(where: { $0.id == id }) else { return }
        let target = min(max(index, 0), saved.count - 1)
        guard target != from else { return }
        saved.insert(saved.remove(at: from), at: target)
        persist()
    }

    func addSaved(text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        saved.insert(ClipItem(kind: .text, text: trimmed), at: 0)
        persist()
    }

    func remove(_ item: ClipItem, from tab: ClipboardTab) {
        if tab == .history { history.removeAll { $0.id == item.id } } else { saved.removeAll { $0.id == item.id } }
        removeUnusedImages()
        persist()
    }

    func clearHistory() {
        history = []
        removeUnusedImages()
        persist()
    }

    func setExcluded(_ identifier: String, _ excluded: Bool) {
        excludedApps.removeAll { $0 == identifier }
        if excluded { excludedApps.append(identifier) }
    }

    // MARK: - Disk

    private struct Saved: Codable {
        var history: [ClipItem]
        var saved: [ClipItem]
    }

    private var file: URL { folder.appendingPathComponent("items.json") }
    private var imagesFolder: URL { folder.appendingPathComponent("images") }

    private func load() {
        guard let data = try? Data(contentsOf: file), let stored = try? JSONDecoder().decode(Saved.self, from: data) else { return }
        history = Array(stored.history.prefix(limit))
        saved = stored.saved
    }

    private func persist() {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard let data = try? JSONEncoder().encode(Saved(history: history, saved: saved)) else { return }
        try? data.write(to: file, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }

    private func removeUnusedImages() {
        let used = Set((history + saved).compactMap(\.imageFile))
        let files = (try? FileManager.default.contentsOfDirectory(atPath: imagesFolder.path)) ?? []
        for name in files where !used.contains(name) {
            try? FileManager.default.removeItem(at: imagesFolder.appendingPathComponent(name))
        }
    }
}

extension KeyShortcut {
    /// ⌥V: the clipboard history (spec CB-2).
    static let optionV = KeyShortcut(keyCode: 9, modifiers: 0x0800, display: "⌥V")
    /// ⌥⇧V: the saved items (spec CB-2).
    static let optionShiftV = KeyShortcut(keyCode: 9, modifiers: 0x0800 | 0x0200, display: "⌥⇧V")
}

extension ClipboardStore {
    // MARK: - Cleaning links (spec CB-13, CB-14)

    /// The item's text as a cleaned link, or nil when it is not a link or has nothing to clean.
    func cleanedLink(_ item: ClipItem) -> LinkCleaner.Result? {
        guard item.kind == .text, let result = LinkCleaner.clean(item.text, rules: linkRules), !result.removed.isEmpty
        else { return nil }
        return result
    }

    /// Cleans the item's link: the clean one comes first in the history and on the clipboard.
    func cleanLink(_ item: ClipItem) {
        guard let result = cleanedLink(item) else { return }
        writeLink(result.url)
        history = ClipboardRules.adding(ClipItem(kind: .text, text: result.url), to: history, limit: limit)
        persist()
    }

    /// Cleans the link on the clipboard and says what happened (spec CB-14).
    func cleanClipboardLink() -> String {
        guard let text = NSPasteboard.general.string(forType: .string),
              let result = LinkCleaner.clean(text, rules: linkRules) else { return "No link on the clipboard" }
        guard !result.removed.isEmpty else { return "Nothing to clean" }
        writeLink(result.url)
        history = ClipboardRules.adding(ClipItem(kind: .text, text: result.url), to: history, limit: limit)
        persist()
        return "Removed " + result.removed.joined(separator: ", ")
    }

    private func writeLink(_ link: String) {
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(link, forType: .string)
        if let url = URL(string: link) { board.setString(url.absoluteString, forType: .URL) }
        lastCount = board.changeCount
    }
}

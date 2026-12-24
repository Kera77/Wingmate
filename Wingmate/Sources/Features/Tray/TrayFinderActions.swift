import AppKit
import SwiftUI

/// What the Finder does with files, here in the Tray, on one file or all the picked ones (spec FT-65…FT-74).
extension TrayStore {
    /// More than this many open only when asked twice (spec FT-65).
    static let opensAtOnce = 10

    /// Without the files inside a folder that is in the list too: they go with it.
    nonisolated static func topmost(_ urls: [URL]) -> [URL] {
        urls.filter { url in !urls.contains { url.path.hasPrefix($0.path + "/") } }
    }

    /// The folder on show; nil: the Tray itself.
    private var shownFolder: URL? {
        if TrayBrowser.shared.isLarge { return TrayBrowser.shared.location }
        if selectedFolder == Self.screenshotsID { return ScreenshotFiles.folder }
        return folders.first { $0.id == selectedFolder }.flatMap(url(of:))
    }

    /// The picked files, or with none the clicked one, or the one under the mouse.
    private var keyTargets: [URL] {
        let urls = selection.isEmpty ? (selection.enlarged ?? selection.pointed).map { [$0] } ?? [] : selection.ordered
        return urls.filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    func handleCommand(_ key: String) -> Bool {
        switch key {
        case "a": selection.selectAll()
        // ⌘⌫, the Finder's own: the picked files, else the clicked one, never just the hovered one (spec FT-75).
        case "\u{7F}": return deleteClicked()
        case "o" where !selection.isEmpty: open(selection.ordered)
        case "c" where !keyTargets.isEmpty: copyFiles(keyTargets)
        case "v": return paste()
        case "z": return undo()
        default: return false
        }
        return true
    }

    private func deleteClicked() -> Bool {
        if !selection.isEmpty {
            deleteSelected()
        } else if let clicked = selection.enlarged {
            selection.clear()
            delete(dragging: clicked)
        } else {
            return false
        }
        return true
    }

    // MARK: - Opening (spec FT-65)

    func open(_ urls: [URL]) {
        let question = "Do it again to open \(urls.count) items"
        if urls.count > Self.opensAtOnce, fileActions.state != .message(question) { return fileActions.report(question) }
        let folders = urls.filter(TrayUnzip.isFolder)
        if urls.count == 1, let folder = folders.first, TrayBrowser.shared.isLarge { return TrayBrowser.shared.go(to: folder) }
        let rest = urls.filter { !folders.contains($0) }
        let zips = rest.filter(TrayUnzip.isZip)
        // Each app gets its files together; an app is started itself.
        let byApp = Dictionary(grouping: rest.filter { !zips.contains($0) }) { url in
            url.pathExtension == "app" ? nil : NSWorkspace.shared.urlForApplication(toOpen: url)
        }
        for (app, files) in byApp {
            if let app { Self.open(files, with: app) } else { files.forEach { NSWorkspace.shared.open($0) } }
        }
        Task {
            // One after the other: each may ask for its password.
            var failed = 0
            for zip in zips {
                let isOwn = ownItem(zip) != nil
                guard let result = await TrayUnzip.unzip(zip, report: fileActions.report) else {
                    failed += 1
                    continue
                }
                if isOwn { add([result]) }
            }
            if failed > 0, zips.count > 1 {
                fileActions.report("\(failed) of \(zips.count) zips not unzipped")
            } else if !folders.isEmpty {
                fileActions.report("Folders open one at a time: double-click one")
            }
        }
    }

    static func open(_ urls: [URL], with app: URL) {
        NSWorkspace.shared.open(urls, withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
    }

    /// Space: the picked files, else the one under the mouse (spec FT-8, FT-68).
    func preview(_ url: URL) {
        if selection.urls.count > 1 {
            TrayQuickLook.shared.toggle(selection.ordered, first: url)
        } else {
            TrayQuickLook.shared.toggle(url)
        }
    }

    // MARK: - Dragging out (spec FT-66)

    func drag(from url: URL) -> TrayDrag {
        selection.keep()
        let urls = selection.urls.contains(url) ? Self.topmost(selection.ordered) : [url]
        // Known from the start: once moved, a file is no longer found by its old place.
        let own = urls.reduce(into: [URL: TrayItem]()) { $0[$1] = ownItem($1) }
        return TrayDrag(urls: urls, move: own.count == urls.count) { [weak self] gone in
            self?.remove(gone.compactMap { own[$0] })
        }
    }

    // MARK: - Copying (spec FT-67, FT-70, FT-72)

    func copyFiles(_ urls: [URL]) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects(Self.topmost(urls) as [NSURL])
    }

    func copyPaths(_ urls: [URL]) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(urls.map(\.path).joined(separator: "\n"), forType: .string)
    }

    /// False without files on the clipboard.
    func paste(from pasteboard: NSPasteboard = .general) -> Bool {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        guard let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL], !urls.isEmpty else { return false }
        guard let folder = shownFolder else {
            add(urls)
            return true
        }
        make("Copying…", failed: "Some files could not be copied here", count: urls.count, inTray: false) {
            urls.compactMap { url in
                let isThere = url.deletingLastPathComponent().standardizedFileURL == folder.standardizedFileURL
                return Self.copy(url, into: folder, named: isThere ? Self.copyName(url.lastPathComponent) : url.lastPathComponent)
            }
        }
        return true
    }

    func duplicate(_ urls: [URL]) {
        let urls = Self.topmost(urls)
        let places = urls.map { ($0, TrayFileActions.destination(for: $0, trayFolder: folder)) }
        let isOwn = urls.contains { ownItem($0) != nil }
        make("Duplicating…", failed: "Some files could not be duplicated", count: urls.count, inTray: isOwn) {
            places.compactMap { Self.copy($0, into: $1, named: Self.copyName($0.lastPathComponent)) }
        }
    }

    func compress(_ urls: [URL]) {
        let urls = Self.topmost(urls)
        guard let first = urls.first else { return }
        let place = TrayFileActions.destination(for: first, trayFolder: folder)
        make("Compressing…", failed: "Could not compress", count: 1, inTray: ownItem(first) != nil) {
            Self.zip(urls, into: place).map { [$0] } ?? []
        }
    }

    /// New files made in the background; the Tray's own ones join it, on top.
    private func make(_ text: String, failed: String, count: Int, inTray: Bool, _ work: @escaping @Sendable () -> [URL]) {
        fileActions.report(text)
        Task {
            let made = await Task.detached(priority: .userInitiated, operation: work).value
            fileActions.report(made.count < count ? failed : "")
            if inTray { add(made) }
            refreshShownFiles()
            TrayBrowser.shared.reload()
        }
    }

    /// "name copy.ext", like the Finder's.
    nonisolated static func copyName(_ name: String) -> String {
        let ext = (name as NSString).pathExtension
        let base = (name as NSString).deletingPathExtension
        return ext.isEmpty ? "\(base) copy" : "\(base) copy.\(ext)"
    }

    nonisolated static func copy(_ url: URL, into folder: URL, named name: String) -> URL? {
        // A folder does not go into itself.
        guard !(folder.standardizedFileURL.path + "/").hasPrefix(url.standardizedFileURL.path + "/") else { return nil }
        let target = freeName(for: name, in: folder)
        return (try? FileManager.default.copyItem(at: url, to: target)) == nil ? nil : target
    }

    /// "name.ext.zip", or "Archive.zip" for several; made in a hidden folder first, so a failed one leaves nothing.
    nonisolated static func zip(_ urls: [URL], into folder: URL) -> URL? {
        guard let first = urls.first else { return nil }
        let files = FileManager.default
        let staging = folder.appendingPathComponent(".wingmate-zip-\(UUID().uuidString)")
        let items = staging.appendingPathComponent("items")
        defer { try? files.removeItem(at: staging) }
        guard (try? files.createDirectory(at: items, withIntermediateDirectories: true)) != nil else { return nil }
        var isFolder: ObjCBool = false
        files.fileExists(atPath: first.path, isDirectory: &isFolder)
        // For a single file --keepParent would put its enclosing folder in the zip too.
        var source = (isFolder.boolValue ? ["--keepParent"] : []) + [first.path]
        if urls.count > 1 {
            // ditto takes one source: the files are gathered in one folder (clones on the same disk).
            for url in urls where copy(url, into: items, named: url.lastPathComponent) == nil { return nil }
            source = [items.path]
        }
        let archive = staging.appendingPathComponent("archive.zip")
        let result = ProcessRunner.run("/usr/bin/ditto", ["-c", "-k", "--sequesterRsrc"] + source + [archive.path], timeout: 600)
        guard result?.succeeded == true else { return nil }
        let target = freeName(for: urls.count > 1 ? "Archive.zip" : first.lastPathComponent + ".zip", in: folder)
        return (try? files.moveItem(at: archive, to: target)) == nil ? nil : target
    }

    // MARK: - Undo (spec FT-71)

    /// Out of the tray only; ⌘Z puts them back.
    func takeOut(_ taken: [TrayItem]) {
        let places = items.enumerated().filter { place in taken.contains { $0.id == place.element.id } }
        guard !places.isEmpty else { return }
        fileActions.undoable.append(.removed(places.map { (index: $0.offset, item: $0.element) }))
        remove(taken)
    }

    /// False with nothing to bring back.
    func undo() -> Bool {
        if case .renamed = fileActions.state {
            fileActions.undoRename()
            return true
        }
        guard let last = fileActions.undoable.popLast() else { return false }
        switch last {
        case .removed(let places): putBack(places)
        case .trashed(let files):
            make("Putting back…", failed: "Some files could not be put back", count: files.count, inTray: false) {
                files.compactMap { original, trashed in
                    let target = Self.freeName(for: original.lastPathComponent, in: original.deletingLastPathComponent())
                    return (try? FileManager.default.moveItem(at: trashed, to: target)) == nil ? nil : target
                }
            }
        }
        return true
    }

    // MARK: - Sharing (spec FT-74)

    func share(_ urls: [URL], with name: NSSharingService.Name) {
        guard let service = NSSharingService(named: name), service.canPerform(withItems: urls) else {
            return fileActions.report("These files cannot be sent this way")
        }
        // Its window shows only for the app in front.
        NSApp.activate(ignoringOtherApps: true)
        service.perform(withItems: urls)
    }
}

/// The right-click menu of several picked files (spec FT-59, FT-65…FT-74).
struct TrayPickedMenu: View {
    let store: TrayStore

    var body: some View {
        let urls = store.selection.ordered
        Button("Open \(urls.count) Items") { store.open(urls) }
        TrayOpenWithMenu(urls: urls)
        Button("Quick Look") { TrayQuickLook.shared.toggle(urls) }
        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting(urls) }
        Divider()
        TrayCopyMenu(urls: urls, store: store)
        Divider()
        Button(store.selection.deleteTitle) { store.deleteSelected() }
    }
}

/// Copy, Duplicate, Compress, Share and, in a folder of the large Tray, New Folder with Selection.
struct TrayCopyMenu: View {
    let urls: [URL]
    let store: TrayStore

    var body: some View {
        let browser = TrayBrowser.shared
        Button("Copy") { store.copyFiles(urls) }
        Button("Copy Path") { store.copyPaths(urls) }
        Button("Duplicate") { store.duplicate(urls) }
        Button("Compress") { store.compress(urls) }
        Menu("Share") {
            Button("AirDrop") { store.share(urls, with: .sendViaAirDrop) }
            Button("Mail") { store.share(urls, with: .composeEmail) }
            Button("Messages") { store.share(urls, with: .composeMessage) }
        }
        if browser.isLarge, let location = browser.location, location != TrayBrowser.trash {
            Button("New Folder with Selection") { browser.newFolder(with: TrayStore.topmost(urls), actions: store.fileActions) }
        }
    }
}

/// The apps that open every one of the files, the usual one first (spec FT-69). A view of its own,
/// so the apps are looked up only when the menu opens, not for every file on every redraw.
struct TrayOpenWithMenu: View {
    let urls: [URL]

    var body: some View {
        let usual = urls.first.flatMap { NSWorkspace.shared.urlForApplication(toOpen: $0) }
        let apps = Self.apps(for: urls)
        Menu("Open With") {
            if let usual, apps.contains(usual) {
                button(usual, suffix: " (default)")
                Divider()
            }
            ForEach(apps.filter { $0 != usual }, id: \.self) { button($0) }
            Divider()
            Button("Other…", action: chooseApp)
        }
    }

    private func button(_ app: URL, suffix: String = "") -> some View {
        Button { TrayStore.open(urls, with: app) } label: {
            Image(nsImage: Self.smallIcon(app))
            Text(FileManager.default.displayName(atPath: app.path) + suffix)
        }
    }

    static func apps(for urls: [URL]) -> [URL] {
        guard let first = urls.first else { return [] }
        let others = urls.dropFirst().map { Set(NSWorkspace.shared.urlsForApplications(toOpen: $0)) }
        return NSWorkspace.shared.urlsForApplications(toOpen: first)
            .filter { app in others.allSatisfy { $0.contains(app) } }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    private static func smallIcon(_ app: URL) -> NSImage {
        let icon = NSWorkspace.shared.icon(forFile: app.path)
        icon.size = NSSize(width: 16, height: 16)
        return icon
    }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.application]
        panel.prompt = "Open"
        NSApp.activate()
        guard panel.runModal() == .OK, let app = panel.url else { return }
        TrayStore.open(urls, with: app)
    }
}

import AppKit
import CoreServices
import Foundation

/// The Finder sidebar's Favourites, read and changed in place, so the Tray and the Finder show the
/// same list both ways (spec FT-54).
/// shortcut: LSSharedFileList is deprecated but still the only way to the Finder's list; if a macOS drops it, the list is empty.
@MainActor
enum FinderFavourites {
    static let changed = Notification.Name("WingmateFinderFavouritesChanged")

    private static let list: LSSharedFileList? = {
        let list = LSSharedFileListCreate(nil, "com.apple.LSSharedFileList.FavoriteItems" as CFString, nil)?.takeRetainedValue()
        if let list {
            // The Finder changed the list: the sidebar reads it again.
            LSSharedFileListAddObserver(list, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue, { _, _ in
                NotificationCenter.default.post(name: FinderFavourites.changed, object: nil)
            }, nil)
        }
        return list
    }()

    private static func items() -> [LSSharedFileListItem] {
        guard let list else { return [] }
        var seed: UInt32 = 0
        return LSSharedFileListCopySnapshot(list, &seed)?.takeRetainedValue() as? [LSSharedFileListItem] ?? []
    }

    private static func url(of item: LSSharedFileListItem) -> URL? {
        let flags = UInt32(kLSSharedFileListNoUserInteraction | kLSSharedFileListDoNotMountVolumes)
        return LSSharedFileListItemCopyResolvedURL(item, flags, nil)?.takeRetainedValue() as URL?
    }

    /// The favourite folders on disk; Recents, AirDrop and the like have none and are left out.
    static var urls: [URL] {
        items().compactMap(url).filter { $0.isFileURL && FileManager.default.fileExists(atPath: $0.path) }
    }

    /// Added at the end, as the Finder does.
    /// shortcut: needs at least one favourite to add after (kLSSharedFileListItemLast crashes in Swift); the Finder always has some.
    static func add(_ url: URL) {
        guard let list, let last = items().last else { return }
        _ = LSSharedFileListInsertItemURL(list, last, nil, nil, url as CFURL, nil, nil)
    }

    static func remove(_ url: URL) {
        guard let list else { return }
        for item in items() where Self.url(of: item)?.standardizedFileURL == url.standardizedFileURL {
            LSSharedFileListItemRemove(list, item)
        }
    }
}

// MARK: - The browser's favourites and places (spec FT-54, FT-55)

extension TrayBrowser {
    /// The Finder's list read again, after the Finder or the Tray changed it (spec FT-54).
    func refreshFavourites() {
        let symbols = [
            "Applications": "square.grid.2x2", "Desktop": "menubar.dock.rectangle", "Documents": "doc", "Downloads": "arrow.down.circle"
        ]
        let found = FinderFavourites.urls.map { url in
            Place(title: FileManager.default.displayName(atPath: url.path), symbol: symbols[url.lastPathComponent] ?? "folder", url: url)
        }
        if favourites != found { favourites = found }
    }

    func isFavourite(_ url: URL) -> Bool { favourites.contains { $0.url.standardizedFileURL == url.standardizedFileURL } }

    func addFavourite(_ url: URL) {
        guard !isFavourite(url) else { return }
        FinderFavourites.add(url)
        refreshFavourites()
    }

    func removeFavourite(_ url: URL) {
        FinderFavourites.remove(url)
        refreshFavourites()
    }

    /// The + of Favourites: a folder picked, the open one offered first (spec FT-54).
    func chooseFavourite() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = "Add"
        panel.directoryURL = location
        NSApp.activate()
        guard panel.runModal() == .OK else { return }
        panel.urls.forEach(addFavourite)
    }

    nonisolated static var trash: URL {
        (try? FileManager.default.url(for: .trashDirectory, in: .userDomainMask, appropriateFor: nil, create: false))
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".Trash")
    }

    /// The fixed places under the favourites (spec FT-55).
    static var locations: [Place] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let iCloud = home.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs")
        var places: [Place] = []
        if FileManager.default.fileExists(atPath: iCloud.path) {
            places.append(Place(title: "iCloud Drive", symbol: "icloud", url: iCloud))
        }
        places.append(Place(title: NSUserName(), symbol: "house", url: home))
        places.append(Place(title: "Trash", symbol: "trash", url: trash))
        return places
    }
}

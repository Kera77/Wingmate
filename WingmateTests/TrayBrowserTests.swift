import Foundation
import Testing
@testable import Wingmate

/// The Tray's browser: sorting and the path (spec FT-38, FT-39).
struct TrayBrowserTests {
    private func entry(_ name: String, folder: Bool = false, size: Int = 0, kind: String = "") -> TrayBrowserEntry {
        TrayBrowserEntry(url: URL(fileURLWithPath: "/tmp/\(name)"), isFolder: folder, size: size, kind: kind)
    }

    @Test func foldersComeFirstThenTheChosenOrder() {
        let entries = [entry("b.txt", size: 5), entry("Zed", folder: true), entry("a.txt", size: 9), entry("Alpha", folder: true)]
        let byName = TrayBrowser.sorted(entries, by: .name).map(\.url.lastPathComponent)
        #expect(byName == ["Alpha", "Zed", "a.txt", "b.txt"])
        let bySize = TrayBrowser.sorted(entries, by: .size).map(\.url.lastPathComponent)
        #expect(bySize == ["Alpha", "Zed", "a.txt", "b.txt"])
        let small = [entry("x", size: 1), entry("y", size: 3)]
        #expect(TrayBrowser.sorted(small, by: .size).map(\.url.lastPathComponent) == ["y", "x"])
    }

    @Test func thePathSkipsTheTopAndUsers() {
        let crumbs = TrayBrowser.crumbs(of: URL(fileURLWithPath: "/Users/me/Documents/Work"))
        #expect(crumbs.map(\.lastPathComponent) == ["me", "Documents", "Work"])
    }

    @Test func aColumnSortsUpThenDownThenClears() {
        let rising = TrayColumnSort.clicked(.size, from: nil)
        #expect(rising == TrayColumnSort(column: .size, ascending: true))
        let down = TrayColumnSort.clicked(.size, from: rising)
        #expect(down == TrayColumnSort(column: .size, ascending: false))
        #expect(TrayColumnSort.clicked(.size, from: down) == nil)
        #expect(TrayColumnSort.clicked(.name, from: down) == TrayColumnSort(column: .name, ascending: true))
        let entries = [entry("b", size: 1), entry("a", size: 3), entry("dir", folder: true)]
        #expect(TrayBrowser.sorted(entries, by: .size, ascending: true).map(\.url.lastPathComponent) == ["dir", "b", "a"])
        #expect(TrayBrowser.sorted(entries, by: .name, ascending: false).map(\.url.lastPathComponent) == ["dir", "b", "a"])
    }

    @Test func anOpenedFolderListsItsFilesOneLevelDeeper() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let inner = root.appendingPathComponent("inner")
        try FileManager.default.createDirectory(at: inner, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data().write(to: inner.appendingPathComponent("file.txt"))
        let top = TrayBrowser.entries(in: root, matching: "")
        #expect(TrayBrowser.tree(top, expanded: [], sort: .name, ascending: nil).count == 1)
        let open = TrayBrowser.tree(top, expanded: [inner.standardizedFileURL], sort: .name, ascending: nil)
        #expect(open.map(\.url.lastPathComponent) == ["inner", "file.txt"])
        #expect(open.map(\.depth) == [0, 1])
    }
}

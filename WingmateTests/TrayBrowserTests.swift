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
}

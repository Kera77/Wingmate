import AppKit
import CoreGraphics
import Foundation
import SwiftUI
import Testing
@testable import Wingmate

/// The file tray: its folder, tabs, drag-out and downloads (spec FT-4c, FT-11b, FT-15).
@MainActor
struct TrayTests {
    @MainActor @Test func trayKnowsItsOwnFolder() {
        let folder = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("TrayTests-\(UUID().uuidString)")
        let defaults = UserDefaults(suiteName: "TrayTests-\(UUID().uuidString)") ?? .standard
        #expect(TrayStore(defaults: defaults, folder: folder).folder == folder)
    }

    @Test func renameSelectsTheNameAndTakesTheWholeTypedName() {
        let file = URL(fileURLWithPath: "/tmp/Report.final.pdf")
        #expect(TrayFileActions.renamed(file, to: "Summary.pdf").lastPathComponent == "Summary.pdf")
        #expect(TrayFileActions.renamed(file, to: "Summary.txt").lastPathComponent == "Summary.txt")
        #expect(TrayRenameCard.nameLength(of: file) == "Report.final".count)
        #expect(TrayRenameCard.nameLength(of: URL(fileURLWithPath: "/tmp/Box", isDirectory: true)) == 3)
        #expect(TrayRenameCard.nameLength(of: URL(fileURLWithPath: "/tmp/README")) == 6)
    }

    @Test func dragOutOffersMoveOnlyForTrayFilesOutside() {
        #expect(TrayDragOut.operations(move: true, outside: true) == [.copy, .move])
        #expect(TrayDragOut.operations(move: false, outside: true) == .copy)
        #expect(TrayDragOut.operations(move: true, outside: false) == [.copy, .move])
        #expect(TrayDragOut.operations(move: false, outside: false) == [.copy, .move])
    }

    @Test func dragOutNoticesATakenFile() {
        let url = URL(fileURLWithPath: "/tmp/x/a.txt")
        #expect(TrayDragOut.tookFile(url) { _ in false })
        #expect(!TrayDragOut.tookFile(url) { _ in true })
    }

    @MainActor @Test func trayListModeIsKeptPerTab() {
        let folder = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("TrayTests-\(UUID().uuidString)")
        let defaults = UserDefaults(suiteName: "TrayTests-\(UUID().uuidString)") ?? .standard
        // The old shared choice carries over to every tab that has none yet.
        defaults.set(true, forKey: "trayShowsList")
        let store = TrayStore(defaults: defaults, folder: folder)
        #expect(store.showsList)
        store.showsList = false
        store.selectedFolder = TrayStore.screenshotsID
        #expect(store.showsList)
        store.showsList = false
        store.selectedFolder = nil
        store.showsList = true
        let reopened = TrayStore(defaults: defaults, folder: folder)
        #expect(reopened.showsList)
        reopened.selectedFolder = TrayStore.screenshotsID
        #expect(!reopened.showsList)
    }

    @MainActor @Test func trayAndScreenshotsKeepTheirColour() {
        let folder = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("TrayTests-\(UUID().uuidString)")
        let defaults = UserDefaults(suiteName: "TrayTests-\(UUID().uuidString)") ?? .standard
        let store = TrayStore(defaults: defaults, folder: folder)
        #expect(store.colour(ofFixed: "tray") == 2)
        #expect(store.colour(ofFixed: "screenshots") == 3)
        store.setColour(6, ofFixed: "screenshots")
        let reopened = TrayStore(defaults: defaults, folder: folder)
        #expect(reopened.colour(ofFixed: "screenshots") == 6)
        #expect(reopened.colour(ofFixed: "tray") == 2)
    }

    @Test func downloadNoticeCountsOnlyJustFinishedFiles() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let now = Date()
        let old = folder.appendingPathComponent("old.pdf")
        let partial = folder.appendingPathComponent("big.zip.crdownload")
        let fresh = folder.appendingPathComponent("fresh.zip")
        for url in [old, partial, fresh] { try Data("x".utf8).write(to: url) }
        try FileManager.default.setAttributes([.modificationDate: now.addingTimeInterval(-60)], ofItemAtPath: old.path)
        let found = DownloadWatcher.finishedFiles(in: folder, now: now).map(\.url.lastPathComponent)
        #expect(found == ["fresh.zip"])
    }

    @Test func downloadNoticeGoesByItselfAndYieldsToOthers() {
        let notices = NoticeService()
        let file = URL(fileURLWithPath: "/tmp/a.zip")
        notices.showDownload(file)
        #expect(notices.notice?.download == file)
        #expect(notices.notice?.source == "Downloads")
        notices.show(StickyNotice(title: "Claude finished", detail: "app", date: Date()))
        notices.showDownload(file)
        #expect(notices.notice?.download == nil)
    }

    @Test func downloadsLeaveOnTheirOwnSchedule() throws {
        let name = "TrayTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        let store = TrayStore(defaults: defaults, folder: home.appendingPathComponent("Tray"))
        #expect(store.keepsDownloads)
        #expect(store.downloadRetentionDays == 3)
        let lasting = home.appendingPathComponent("Lasting")
        try FileManager.default.createDirectory(at: lasting, withIntermediateDirectories: true)
        let dropped = lasting.appendingPathComponent("dropped.txt")
        let downloaded = lasting.appendingPathComponent("downloaded.txt")
        try Data("x".utf8).write(to: dropped)
        try Data("y".utf8).write(to: downloaded)
        store.add([dropped])
        store.addDownload(downloaded)
        #expect(store.items.first?.download == true)
        #expect(store.items.count == 2)
        // Four days later the download is gone from the tray, the dropped file (never) stays.
        store.dropExpired(now: Date().addingTimeInterval(4 * 86_400))
        #expect(store.items.map(\.name) == ["dropped.txt"])
        #expect(FileManager.default.fileExists(atPath: downloaded.path))
        // Switched off: downloads stay out.
        store.keepsDownloads = false
        store.addDownload(downloaded)
        #expect(store.items.count == 1)
    }
}

/// Picking several files and the side strips (spec FT-59, FT-60).
@MainActor
struct TraySelectionTests {
    private let files = ["a", "b", "c", "d"].map { URL(fileURLWithPath: "/tmp/tray/\($0)") }

    @Test func clicksPickFilesAndRanges() {
        let selection = TraySelection()
        selection.show(files, isTray: true)
        selection.click(files[0], range: false)
        selection.click(files[2], range: true)
        #expect(selection.urls == Set(files[0...2]))
        selection.click(files[1], range: false)
        #expect(selection.urls == [files[0], files[2]])
        #expect(selection.deleteTitle == "Remove 2 from Tray")
        selection.click(URL(fileURLWithPath: "/tmp/elsewhere"), range: false)
        #expect(selection.urls.count == 2)
        // A plain click starts the next range.
        selection.clear(anchor: files[3])
        #expect(selection.isEmpty)
        selection.click(files[2], range: true)
        #expect(selection.urls == [files[2], files[3]])
    }

    @Test func filesOutOfSightLeaveTheSelection() {
        let selection = TraySelection()
        selection.show(files, isTray: true)
        selection.selectAll()
        selection.show([files[1]], isTray: true)
        #expect(selection.urls == [files[1]])
        // The same file in a folder's tab would go to the Trash: never carried over.
        selection.show(files, isTray: false)
        #expect(selection.isEmpty)
        selection.selectAll()
        #expect(selection.deleteTitle == "Move 4 to Trash")
    }

    @Test func deletingTrayFilesKeepsThemOnDisk() throws {
        let name = "TrayTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        defer { try? FileManager.default.removeItem(at: home) }
        let lasting = home.appendingPathComponent("Lasting")
        try FileManager.default.createDirectory(at: lasting, withIntermediateDirectories: true)
        let store = TrayStore(defaults: defaults, folder: home.appendingPathComponent("Tray"))
        let dropped = ["1.txt", "2.txt", "3.txt"].map(lasting.appendingPathComponent)
        for url in dropped { try Data("x".utf8).write(to: url) }
        store.add(dropped)
        store.selection.show(store.shownFiles, isTray: true)
        store.selection.click(store.shownFiles[0], range: false)
        store.selection.click(store.shownFiles[1], range: false)
        let kept = store.items[2].name
        store.deleteSelected()
        #expect(store.items.map(\.name) == [kept])
        #expect(store.selection.isEmpty)
        // Dragged onto the delete strip (spec FT-61).
        let last = store.shownFiles[0]
        #expect(store.deleteTitle(dragging: last) == "Remove from Tray")
        store.delete(dragging: last)
        #expect(store.items.isEmpty)
        #expect(dropped.allSatisfy { FileManager.default.fileExists(atPath: $0.path) })
    }

    /// A picked file takes the others along; in a folder's view a tray file goes to the Trash (spec FT-61).
    @Test func deleteStripSaysWhatItDoes() throws {
        let name = "TrayTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        defer { try? FileManager.default.removeItem(at: home) }
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        let dropped = ["1.txt", "2.txt", "3.txt"].map(home.appendingPathComponent)
        for url in dropped { try Data("x".utf8).write(to: url) }
        let store = TrayStore(defaults: defaults, folder: home.appendingPathComponent("Tray"))
        store.add(dropped)
        let shown = store.shownFiles
        store.selection.show(shown, isTray: true)
        store.selection.click(shown[0], range: false)
        store.selection.click(shown[1], range: false)
        #expect(store.deleteTitle(dragging: shown[0]) == "Remove 2 from Tray")
        #expect(store.deleteTitle(dragging: shown[2]) == "Remove from Tray")
        store.delete(dragging: shown[2])
        #expect(store.items.count == 2)
        store.delete(dragging: shown[0])
        #expect(store.items.isEmpty)
        store.selection.show(shown, isTray: false)
        #expect(store.deleteTitle(dragging: shown[0]) == "Move to Trash")
    }

    @Test func onlyTheSideUnderTheFileOpensWide() {
        let sides = TrayDragSides()
        #expect(sides.target(of: .convert) == 0)
        sides.began([files[0]])
        #expect(sides.target(of: .convert) == TrayDragSides.narrow)
        sides.hover(.airDrop)
        #expect(sides.target(of: .airDrop) == TrayDragSides.wide)
        #expect(sides.target(of: .convert) == TrayDragSides.narrow)
        #expect(sides.target(of: .delete) == TrayDragSides.narrow)
        sides.hover(.delete)
        #expect(sides.target(of: .delete) == TrayDragSides.tall)
        #expect(sides.target(of: .airDrop) == TrayDragSides.narrow)
        // Arrived: the box keeps its size, the panel grows by less, into its own margins (spec FT-63).
        for _ in 0..<120 { sides.step(by: 1.0 / 60) }
        #expect(sides.size(of: .airDrop) == TrayDragSides.narrow)
        #expect(sides.added(by: .airDrop) == TrayDragSides.narrow - 18)
        #expect(sides.added(by: .delete) == TrayDragSides.tall - 10)
        // The file stays until the strips have shrunk away: at once with reduced motion or no display (GitHub's runner).
        sides.ended()
        #expect(sides.file != nil || sides.size(of: .delete) == 0)
        for _ in 0..<120 { sides.step(by: 1.0 / 60) }
        #expect(sides.file == nil)
        #expect(sides.size(of: .delete) == 0)
    }

    /// Steadily to its target, no overshoot and no creeping at the end, which looked like a second
    /// opening; the wide side strips take exactly the delete strip's curve (spec FT-62).
    @Test func stripsMoveSmoothlyAndAlike() {
        func shares(from start: CGFloat, to end: CGFloat) -> [CGFloat] {
            var motion = StripMotion()
            for _ in 0..<120 { _ = motion.step(to: start, by: 1.0 / 60) }
            #expect(motion.size == start)
            var shares: [CGFloat] = []
            while motion.step(to: end, by: 1.0 / 60), shares.count < 120 { shares.append((motion.size - start) / (end - start)) }
            #expect(motion.size == end)
            return shares + [1]
        }
        let side = shares(from: TrayDragSides.narrow, to: TrayDragSides.wide)
        let delete = shares(from: TrayDragSides.narrow, to: TrayDragSides.tall)
        #expect((10...20).contains(side.count))
        #expect(abs(side.count - delete.count) <= 1)
        for (one, other) in zip(side, delete) { #expect(abs(one - other) < 0.02) }
        for (before, after) in zip(side, side.dropFirst()) { #expect(after > before) }
        // The last frames, but the very last, still cover real ground.
        for (before, after) in zip(side, side.dropFirst()).suffix(5).dropLast() { #expect(after - before > 0.04) }
    }

    /// From Convert down to AirDrop the large Tray's column does not narrow and widen again (spec FT-64).
    @Test func columnStaysWideBetweenItsStrips() {
        let sides = TrayDragSides()
        sides.began([files[0]])
        for _ in 0..<120 { sides.step(by: 1.0 / 60) }
        #expect(sides.columnSize == TrayDragSides.narrow)
        sides.hover(.convert)
        for _ in 0..<120 { sides.step(by: 1.0 / 60) }
        #expect(sides.columnSize == TrayDragSides.wide)
        sides.hover(.airDrop)
        for _ in 0..<60 {
            sides.step(by: 1.0 / 60)
            #expect(sides.columnSize >= TrayDragSides.wide - 1)
        }
        #expect(sides.openness(of: .convert) == 0 && sides.openness(of: .airDrop) == 1)
    }

    /// Wider than its page, the large Tray pushed the column on its right out of the panel (spec FT-64).
    @Test func largeTrayFitsItsPage() throws {
        let name = "TrayTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        defer { try? FileManager.default.removeItem(at: home) }
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        let dropped = (1...12).map { home.appendingPathComponent("\($0).txt") }
        for url in dropped { try Data("x".utf8).write(to: url) }
        let store = TrayStore(defaults: defaults, folder: home.appendingPathComponent("Tray"))
        store.add(dropped)
        for panel in [700, 960, 1300] as [CGFloat] {
            let page = panel - 2 * NotchView.pageMargin
            let controller = NSHostingController(rootView: TrayBrowserView(store: store, panelWidth: panel))
            let fitted = controller.sizeThatFits(in: CGSize(width: page, height: 300))
            #expect(fitted.width <= page + 0.5, "\(fitted.width) in \(page)")
        }
    }

    /// Turned back mid-way it never swings past the narrow strip.
    @Test func stripTurnsBackWithoutOvershoot() {
        var motion = StripMotion()
        for _ in 0..<5 { _ = motion.step(to: TrayDragSides.wide, by: 1.0 / 60) }
        var last = TrayDragSides.wide
        for _ in 0..<60 {
            _ = motion.step(to: TrayDragSides.narrow, by: 1.0 / 60)
            #expect(motion.size >= TrayDragSides.narrow)
            last = motion.size
        }
        #expect(last == TrayDragSides.narrow)
    }
}

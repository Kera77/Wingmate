import AppKit
import CoreGraphics
import Foundation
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

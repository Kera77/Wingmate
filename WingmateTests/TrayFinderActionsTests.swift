import AppKit
import Testing
@testable import Wingmate

/// Several files at once and the Finder's own actions in the Tray (spec FT-65…FT-73).
@MainActor
struct TrayFinderActionsTests {
    private let files = ["a", "b", "c", "d"].map { URL(fileURLWithPath: "/tmp/tray/\($0)") }

    private func withStore(_ names: [String], _ test: (TrayStore, [URL], URL) throws -> Void) throws {
        let name = "TrayFinderTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        defer {
            try? FileManager.default.removeItem(at: home)
            defaults.removePersistentDomain(forName: name)
        }
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        let urls = names.map(home.appendingPathComponent)
        for url in urls { try Data(url.lastPathComponent.utf8).write(to: url) }
        let store = TrayStore(defaults: defaults, folder: home.appendingPathComponent("Tray"))
        try test(store, urls, home)
    }

    @Test func aDoubleClickOnAPickedFileOpensThemAll() {
        let selection = TraySelection()
        selection.show(files, isTray: true)
        for url in files[0...2] { #expect(selection.click(url, count: 1, keys: .command) == .picking) }
        // Plain: the first click leaves the selection for now.
        #expect(selection.click(files[1], count: 1, keys: []) == .picking)
        #expect(selection.click(files[1], count: 2, keys: []) == .opensPicked)
        #expect(selection.urls == Set(files[0...2]))
        // With ⌘ still down the first click takes the file out, the second brings it back.
        #expect(selection.click(files[1], count: 1, keys: .command) == .picking)
        #expect(selection.urls.count == 2)
        #expect(selection.click(files[1], count: 2, keys: .command) == .opensPicked)
        #expect(selection.urls == Set(files[0...2]))
        // A third click does not open them again.
        #expect(selection.click(files[1], count: 3, keys: []) == .picking)
    }

    @Test func aDoubleClickElsewhereOpensOnlyThatFile() {
        let selection = TraySelection()
        selection.show(files, isTray: true)
        for url in files[0...1] { _ = selection.click(url, count: 1, keys: .command) }
        #expect(selection.click(files[3], count: 1, keys: []) == .plain)
        #expect(selection.isEmpty)
        #expect(selection.click(files[3], count: 2, keys: []) == .plain)
    }

    @Test func aPickedFileTakesTheOthersAlong() throws {
        try withStore(["1.txt", "2.txt", "3.txt"]) { store, urls, _ in
            store.add(urls)
            let shown = store.shownFiles
            store.selection.show(shown, isTray: true)
            store.selection.click(shown[0], range: false)
            store.selection.click(shown[1], range: false)
            #expect(store.drag(from: shown[2]).urls == [shown[2]])
            let drag = store.drag(from: shown[1])
            #expect(drag.urls == Array(shown[0...1]) && drag.move)
            // Only the one that really went leaves the tray.
            drag.left([shown[0]])
            #expect(store.items.count == 2)
            // A folder's files are never moved out.
            store.selection.show(shown, isTray: false)
            #expect(!store.drag(from: shown[1]).move)
        }
    }

    @Test func undoPutsTrayFilesBackInTheirPlaces() throws {
        try withStore(["1.txt", "2.txt", "3.txt"]) { store, urls, _ in
            store.add(urls)
            let before = store.items.map(\.id)
            store.takeOut([store.items[0], store.items[2]])
            store.takeOut([store.items[0]])
            #expect(store.items.isEmpty)
            #expect(store.undo())
            #expect(store.undo())
            #expect(store.items.map(\.id) == before)
            let more = store.undo()
            #expect(!more)
        }
    }

    @Test func commandBackspaceDeletesPickedOrClickedFiles() throws {
        try withStore(["1.txt", "2.txt"]) { store, urls, _ in
            store.add(urls)
            store.selection.show(store.shownFiles, isTray: true)
            store.selection.pointed = store.shownFiles[0]
            let event = try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0, windowNumber: 0, context: nil,
                characters: "\u{7F}", charactersIgnoringModifiers: "\u{7F}", isARepeat: false, keyCode: 51
            ))
            let unpicked = store.handleKey(event)
            #expect(!unpicked && store.items.count == 2)
            store.selection.click(store.shownFiles[0], range: false)
            let picked = store.handleKey(event)
            #expect(picked && store.items.count == 1)
            // The clicked, enlarged file; clicked again it is not.
            let last = store.shownFiles[0]
            store.selection.enlarge(last)
            store.selection.enlarge(last)
            let shrunk = store.handleKey(event)
            #expect(!shrunk && store.items.count == 1)
            store.selection.enlarge(last)
            let clicked = store.handleKey(event)
            #expect(clicked && store.items.isEmpty)
        }
    }

    @Test func pasteTakesOnlyFiles() throws {
        try withStore([]) { store, _, _ in
            let board = NSPasteboard(name: NSPasteboard.Name("wingmate-test-\(UUID().uuidString)"))
            defer { board.releaseGlobally() }
            board.clearContents()
            board.setString("text", forType: .string)
            let text = store.paste(from: board)
            #expect(!text)
        }
    }

    @Test func copiesAreNamedLikeTheFinders() throws {
        #expect(TrayStore.copyName("a.png") == "a copy.png")
        #expect(TrayStore.copyName("folder") == "folder copy")
        try withStore(["a.png"]) { _, urls, home in
            #expect(TrayStore.copy(urls[0], into: home, named: "a copy.png")?.lastPathComponent == "a copy.png")
            #expect(TrayStore.copy(urls[0], into: home, named: "a copy.png")?.lastPathComponent == "a copy 2.png")
            let inside = home.appendingPathComponent("inside")
            try FileManager.default.createDirectory(at: inside, withIntermediateDirectories: true)
            #expect(TrayStore.copy(home, into: inside, named: "x") == nil)
        }
        #expect(TrayStore.topmost([files[0], files[0].appendingPathComponent("in"), files[1]]) == [files[0], files[1]])
    }

    @Test func aZipHoldsJustTheFiles() throws {
        try withStore(["a.txt", "b.txt"]) { _, urls, home in
            let one = try #require(TrayStore.zip([urls[0]], into: home))
            let both = try #require(TrayStore.zip(urls, into: home))
            #expect(one.lastPathComponent == "a.txt.zip" && both.lastPathComponent == "Archive.zip")
            // A single file comes out as itself, not in a folder.
            #expect(TrayUnzip.extract(one, password: nil) == .done(home.appendingPathComponent("a 2.txt")))
            guard case .done(let folder) = TrayUnzip.extract(both, password: nil) else { Issue.record("not unzipped"); return }
            #expect(folder.lastPathComponent == "Archive")
            let names = try FileManager.default.contentsOfDirectory(atPath: home.appendingPathComponent("Archive").path)
            #expect(Set(names) == ["a.txt", "b.txt"])
            let left = try FileManager.default.contentsOfDirectory(atPath: home.path)
            #expect(!left.contains { $0.hasPrefix(".wingmate") })
        }
    }
}

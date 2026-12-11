import Foundation
import Testing
@testable import Wingmate

/// Unzipping in the Tray: next to the zip like the Finder, a password on stdin, nothing left on failure (spec FT-44…FT-48).
struct TrayUnzipTests {
    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("unzip-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// Zips `names` (files in a fresh folder) into `zip`, with a password if given.
    private func zip(_ names: [String], into zip: URL, password: String? = nil) throws {
        let source = try folder()
        for name in names { try Data("hi".utf8).write(to: source.appendingPathComponent(name)) }
        let arguments = (password.map { ["-P", $0] } ?? []) + ["-q", zip.path] + names
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        process.arguments = arguments
        process.currentDirectoryURL = source
        try process.run()
        process.waitUntilExit()
    }

    /// A folder's URL gains a slash once it exists: paths are compared.
    private func path(_ outcome: TrayUnzip.Outcome) -> String? {
        if case .done(let url) = outcome { return url.path }
        return nil
    }

    private func visible(_ folder: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).filter { !$0.hasPrefix(".") }.sorted()
    }

    @Test func severalFilesComeOutInAFolderNamedAfterTheZip() throws {
        let place = try folder()
        let archive = place.appendingPathComponent("Photos.zip")
        try zip(["a.txt", "b.txt"], into: archive)
        #expect(path(TrayUnzip.extract(archive, password: nil)) == place.appendingPathComponent("Photos").path)
        #expect(visible(place) == ["Photos", "Photos.zip"])
        #expect(visible(place.appendingPathComponent("Photos")) == ["a.txt", "b.txt"])
    }

    @Test func oneFileComesOutBesideTheZip() throws {
        let place = try folder()
        let archive = place.appendingPathComponent("One.zip")
        try zip(["a.txt"], into: archive)
        #expect(TrayUnzip.extract(archive, password: nil) == .done(place.appendingPathComponent("a.txt")))
    }

    @Test func aPasswordIsAskedAndAWrongOneLeavesNothing() throws {
        let place = try folder()
        let archive = place.appendingPathComponent("Secret.zip")
        try zip(["a.txt", "b.txt"], into: archive, password: "pass")
        #expect(TrayUnzip.extract(archive, password: nil) == .needsPassword)
        #expect(TrayUnzip.extract(archive, password: "nope") == .wrongPassword)
        #expect(visible(place) == ["Secret.zip"])
        #expect(try FileManager.default.contentsOfDirectory(atPath: place.path).allSatisfy { !$0.hasPrefix(".wingmate-unzip") })
        #expect(path(TrayUnzip.extract(archive, password: "pass")) == place.appendingPathComponent("Secret").path)
    }

    @Test func aBrokenZipFails() throws {
        let place = try folder()
        let archive = place.appendingPathComponent("Broken.zip")
        try Data("not a zip".utf8).write(to: archive)
        #expect(TrayUnzip.extract(archive, password: nil) == .failed)
        #expect(visible(place) == ["Broken.zip"])
    }
}

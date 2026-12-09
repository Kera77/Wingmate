import AppKit
import Testing
@testable import Wingmate

/// Change Extension and Convert To in the tray (spec FT-24…FT-26).
@MainActor
struct TrayConversionTests {
    @Test func targetsByKind() {
        #expect(FileConversion.targets(for: URL(fileURLWithPath: "/a/b.jpeg")) == [.png, .heic, .tiff, .gif, .bmp, .pdf])
        #expect(FileConversion.targets(for: URL(fileURLWithPath: "/a/b.mov")) == [.mp4, .m4v, .audioOnly])
        #expect(FileConversion.targets(for: URL(fileURLWithPath: "/a/b.pdf")) == [.pages, .jpegPages, .txt])
        #expect(FileConversion.targets(for: URL(fileURLWithPath: "/a/b.zip")).isEmpty)
    }

    @Test func offersTheTypesOwnExtensions() {
        let jpeg = FileConversion.otherExtensions(for: URL(fileURLWithPath: "/a/b.jpeg"))
        #expect(jpeg.contains("jpg") && !jpeg.contains("jpeg"))
        #expect(FileConversion.otherExtensions(for: URL(fileURLWithPath: "/a/b.zzqq")).isEmpty)
    }

    @Test func convertsAnImageBesideTheOriginal() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("TrayConversion-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let rep = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 4, pixelsHigh: 4, bitsPerSample: 8,
                                                samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        let source = folder.appendingPathComponent("shot.png")
        try #require(rep.representation(using: .png, properties: [:])).write(to: source)
        let made = try await FileConversion.convert(source, to: .jpeg, into: folder)
        #expect(made.map(\.lastPathComponent) == ["shot.jpg"])
        #expect(NSImage(contentsOf: made[0]) != nil)
        #expect(FileManager.default.fileExists(atPath: source.path))
    }
}

import AppKit
import Foundation
import Testing
@testable import Wingmate

/// Redact's patterns, the recent colours and the blur (spec SH-17…SH-21).
struct ScreenshotEditorExtrasTests {
    private func found(_ text: String) -> [String] {
        SensitiveText.ranges(in: text).map { String(text[$0]) }
    }

    @Test func redactFindsSensitiveText() {
        #expect(found("Write to anna.kovacs@example.com today") == ["anna.kovacs@example.com"])
        #expect(found("Card 4111 1111 1111 1111 exp") == ["4111 1111 1111 1111"])
        #expect(found("IBAN HU42 1177 3016 1111 1018 0000 0000") == ["HU42 1177 3016 1111 1018 0000 0000"])
        #expect(found("Server 192.168.1.20 down") == ["192.168.1.20"])
        #expect(found("Call +36 30 123 4567") == ["+36 30 123 4567"])
        #expect(found("key sk_live_51Habc123DEF456ghi789") == ["sk_live_51Habc123DEF456ghi789"])
        #expect(found("Meeting at 10:30 in room 12").isEmpty)
    }

    @Test func recentColoursKeepFiveCustomOnes() throws {
        let defaults = try #require(UserDefaults(suiteName: "recentColours-\(UUID())"))
        RecentEditorColors.remember(EditorColor.red.nsColor, defaults)
        #expect(RecentEditorColors.all(defaults).isEmpty)
        for step in 0..<7 {
            RecentEditorColors.remember(NSColor(srgbRed: CGFloat(step) / 10, green: 0.5, blue: 0.5, alpha: 0.8), defaults)
        }
        let kept = RecentEditorColors.all(defaults)
        #expect(kept.count == 5)
        #expect(EditorColor.hex(kept[0]) == "#998080CC")
    }

    @Test func hexRoundTrips() throws {
        let color = try #require(EditorColor.color(hex: "#3366CC80"))
        #expect(EditorColor.hex(color) == "#3366CC80")
    }

    @Test func blurChangesThePixels() throws {
        let size = 64
        let context = try #require(CGContext(
            data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(NSColor.white.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: size, height: size))
        context.setFillColor(NSColor.black.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: size / 2, height: size))
        let image = try #require(context.makeImage())
        let blurred = try #require(AnnotationEffects.blurred(image, radius: 8))
        #expect(blurred.width == size)
        #expect(blurred.dataProvider?.data as Data? != image.dataProvider?.data as Data?)
    }
}

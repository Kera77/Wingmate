import AppKit
import Foundation
import Testing
@testable import Wingmate

/// The menu bar tint.
struct MenuBarTintTests {
    @Test func hexColorsRoundTrip() throws {
        let rgb = try #require(TintColor.rgb("#7F5AF0"))
        #expect(TintColor.hex(red: rgb.red, green: rgb.green, blue: rgb.blue) == "#7F5AF0")
        #expect(TintColor.rgb("nope") == nil)
    }

    @Test func theStripCoversTheMenuBarOnly() throws {
        let screen = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let frame = try #require(MenuBarTintService.menuBarFrame(screen: screen, visible: CGRect(x: 0, y: 0, width: 1512, height: 945)))
        #expect(frame == CGRect(x: 0, y: 945, width: 1512, height: 37))
        // The menu bar's own window is a point lower than the room on a display with a notch.
        let drawn = MenuBarTintService.menuBarFrame(screen: screen, visible: CGRect(x: 0, y: 0, width: 1512, height: 943), drawn: 38)
        #expect(drawn?.height == 38)
        #expect(drawn?.maxY == 982)
        // The notch's place is left clear.
        let gap = MenuBarTintService.notchGap(
            screenWidth: 1512, left: CGRect(x: 0, y: 945, width: 660, height: 37),
            right: CGRect(x: 852, y: 945, width: 660, height: 37), screenMinX: 0
        )
        #expect(gap == 660...852)
        #expect(MenuBarTintService.notchGap(screenWidth: 1512, left: nil, right: nil, screenMinX: 0) == nil)
        // A menu bar that hides by itself leaves no room: no strip.
        #expect(MenuBarTintService.menuBarFrame(screen: screen, visible: screen) == nil)
        // The black strip over a white wallpaper (spec MB-20).
        let white = FileManager.default.temporaryDirectory.appendingPathComponent("mb20-white.png")
        let canvas = try #require(CGContext(data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0,
                                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        canvas.setFillColor(CGColor(gray: 1, alpha: 1))
        canvas.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
        let whiteImage = try #require(canvas.makeImage())
        try #require(NSBitmapImageRep(cgImage: whiteImage).representation(using: .png, properties: [:])).write(to: white)
        let image = try #require(MenuBarWallpaper.blackened(white, size: CGSize(width: 10, height: 10), bar: 3))
        let rep = NSBitmapImageRep(cgImage: image)
        #expect(rep.colorAt(x: 5, y: 1)?.usingColorSpace(.deviceGray)?.whiteComponent ?? 1 < 0.05)
        #expect(rep.colorAt(x: 5, y: 8)?.usingColorSpace(.deviceGray)?.whiteComponent ?? 0 > 0.95)
    }

    @Test func darkModeUsesItsOwnPairUnlessShared() {
        var style = MenuBarTintStyle()
        style.sameInBoth = false
        #expect(style.pair(dark: true) == style.dark)
        style.sameInBoth = true
        #expect(style.pair(dark: true) == style.light)
    }

    @Test func gradientTakesAnOptionalMiddleColor() throws {
        var style = MenuBarTintStyle()
        style.kind = .gradient
        #expect(style.colors(dark: false) == [style.light.start, style.light.end])
        style.direction = .rightToLeft
        #expect(style.colors(dark: false) == [style.light.end, style.light.start])
        style.direction = .center
        #expect(style.colors(dark: false) == [style.light.start, MenuBarTintStyle.defaultMiddle, style.light.end])
        style.light.middle = "#112233"
        #expect(style.colors(dark: false)[1] == "#112233")
        style.kind = .solid
        #expect(style.colors(dark: false) == [style.light.start, style.light.start])
        // Settings saved before v0.70 have no middle colour and still load.
        let json = "{\"kind\":\"Gradient\",\"direction\":\"Left to right\",\"light\":{\"start\":\"#000000\",\"end\":\"#FFFFFF\"},"
            + "\"dark\":{\"start\":\"#000000\",\"end\":\"#FFFFFF\"},\"sameInBoth\":true,\"opacity\":0.5}"
        let old = Data(json.utf8)
        let decoded = try JSONDecoder().decode(MenuBarTintStyle.self, from: old)
        #expect(decoded.usesMiddle == nil)
        #expect(decoded.colors(dark: false).count == 2)
        // The old Middle color switch loads as Center (spec MB-15).
        var middle = MenuBarTintStyle()
        middle.kind = .gradient
        middle.usesMiddle = true
        #expect(middle.migrated().direction == .center)
        #expect(middle.migrated().colors(dark: false).count == 3)
    }
}

@Suite struct MiddleStopTests {
    @Test func snapsNearTheMarks() {
        #expect(MenuBarTintStyle.snapped(0.52) == 0.5)
        #expect(MenuBarTintStyle.snapped(0.31) == 1.0 / 3)
        #expect(MenuBarTintStyle.snapped(0.69) == 2.0 / 3)
        #expect(MenuBarTintStyle.snapped(0.42) == 0.42)
        #expect(MenuBarTintStyle.snapped(0.02) == 0.1)
    }

    @Test func middleStandsWhereSet() {
        var style = MenuBarTintStyle()
        style.kind = .gradient
        style.direction = .center
        #expect(style.stops(dark: false).map(\.location) == [0, 0.5, 1])
        style.middleStop = 0.25
        #expect(style.stops(dark: false).map(\.location) == [0, 0.25, 1])
        style.direction = .horizontal
        #expect(style.stops(dark: false).map(\.location) == [0, 1])
    }

    @Test func threeStopsKeepTheirOrder() {
        var style = MenuBarTintStyle()
        style.kind = .gradient
        style.direction = .center
        style.move(.start, to: 0.2)
        style.move(.end, to: 0.8)
        #expect(style.stops(dark: false).map(\.location) == [0, 0.2, 0.5, 0.8, 1])
        // Knobs cannot pass each other.
        style.move(.start, to: 0.9)
        #expect(style.startLocation == 0.5 - MenuBarTintStyle.stopGap)
        style.move(.middle, to: 0.1)
        #expect(abs(style.middleLocation - 0.5) < 0.0001)
        // Near a mark it snaps.
        style.move(.end, to: 0.65)
        #expect(style.endLocation == 2.0 / 3)
    }

    /// Following the notch, the gradient turns at the notch's edges and ends a fixed way from them (spec MB-29, MB-32).
    @Test func notchStopsTurnAtTheBandsEdges() {
        var style = MenuBarTintStyle(kind: .gradient, direction: .center)
        #expect(!style.isFollowingNotch)
        style.followsNotch = true
        #expect(style.isFollowingNotch)
        #expect(style.notchLocations(band: 0.5...0.75, fade: 0.125) == [0, 0.375, 0.5, 0.625, 0.75, 0.875, 1])
        // The Color stops knobs do not count, and the fade stays on the display.
        style.startStop = 0.25
        style.endStop = 0.75
        #expect(style.notchLocations(band: 0.125...0.75, fade: 0.25) == [0, 0, 0.125, 0.4375, 0.75, 1, 1])
        #expect(TintColor.mixed("#000000", "#FF8000", share: 0.5) == "#804000")
    }

    /// The gradient's band is the notch as drawn, off-centre and kept on the display (spec MB-28).
    @MainActor @Test func notchBandFollowsTheDrawnNotch() {
        #expect(NotchBandReporter.band(offset: 0, width: 200, screenWidth: 1000) == 400...600)
        #expect(NotchBandReporter.band(offset: 50, width: 300, screenWidth: 1000) == 400...700)
        #expect(NotchBandReporter.band(offset: 0, width: 1200, screenWidth: 1000) == 0...1000)
        let service = MenuBarTintService.shared, screen = CGRect(x: -9000, y: 0, width: 1000, height: 600)
        service.setNotchBand(400...700, screen: screen)
        #expect(service.notchBand(screen: screen) == 400...700)
        service.setNotchBand(nil, screen: screen)
        #expect(service.notchBand(screen: screen) == nil)
    }

    /// The glass takes the menu bar's colours mixed, its blacks left out (spec MB-26).
    @Test func glassColorFollowsTheMenuBar() throws {
        var style = MenuBarTintStyle(kind: .solid)
        style.light = .init(start: "#FF0000", end: "#0000FF", middle: "#00FF00")
        #expect(style.glassColor(dark: false) == nil)
        style.tintsNotchGlass = true
        #expect(try #require(style.glassColor(dark: false)).redComponent == 1)
        style.kind = .gradient
        let mixed = try #require(style.glassColor(dark: false))
        #expect(mixed.redComponent == 0.5 && mixed.blueComponent == 0.5)
        style.direction = .center
        style.light = .init(start: "#000000", end: "#050505", middle: "#00FF00")
        #expect(try #require(style.glassColor(dark: false)).greenComponent == 1)
        style.light = .init(start: "#000000", end: "#000000", middle: "#000000")
        #expect(style.glassColor(dark: false) == nil)
        style.kind = .off
        #expect(style.glassColor(dark: false) == nil)
    }

    /// The Dev window's settings never put a strip on the real menu bar (spec MB-33).
    @MainActor @Test func devWindowLeavesTheMenuBarAlone() throws {
        let name = "MenuBarTintTests.dev"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let service = MenuBarTintService(defaults: defaults, tintsMenuBar: false)
        service.style.kind = .solid
        #expect(!NSApp.windows.contains { $0 is MenuBarTintPanel })
    }

    /// Focusing text must not recolour what the colour panel was last opened for (spec MB-34).
    @Test func onlyTheColorPanelItselfPicksAColor() {
        #expect(!ColorPanelBridge.isChosen(panelVisible: false, panelInUse: false, textFocusedElsewhere: true))
        #expect(!ColorPanelBridge.isChosen(panelVisible: false, panelInUse: false, textFocusedElsewhere: false))
        #expect(!ColorPanelBridge.isChosen(panelVisible: true, panelInUse: false, textFocusedElsewhere: true))
        #expect(ColorPanelBridge.isChosen(panelVisible: true, panelInUse: true, textFocusedElsewhere: true))
        #expect(ColorPanelBridge.isChosen(panelVisible: true, panelInUse: false, textFocusedElsewhere: false))
    }
}

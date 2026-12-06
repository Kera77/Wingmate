import Foundation
import SwiftUI
import Testing
@testable import Wingmate

/// Designs, blur, panel opacity and the pill (spec D-1…D-7).
@MainActor
struct DesignTests {
    /// The hover fills a label with its own box exactly; only bare symbols and text get room (spec D-41).
    @Test func hoverStaysInsideItsBox() {
        #expect(HoverHighlight.outset(height: 24) == 0)
        #expect(HoverHighlight.outset(height: 14) == 3)
    }

    private func makeDefaults() -> UserDefaults {
        let name = "DesignTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name) ?? .standard
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func blackIsTheDefaultDesignAndTheChoiceIsKept() {
        let defaults = makeDefaults()
        let settings = AppSettings(defaults: defaults)
        #expect(settings.design == .black)
        #expect(settings.keepsPhoneInDock)
        settings.design = .blend
        #expect(AppSettings(defaults: defaults).design == .blend)
        #expect(NotchDesign.wingmate.map(\.title) == ["Black", "Glass", "Black to glass", "Black over glass"])
    }

    /// The Liquid glass style above the designs gives back the Wingmate design when turned off (spec LG-1).
    @Test func liquidGlassStyleKeepsTheWingmateDesign() {
        let defaults = makeDefaults()
        let settings = AppSettings(defaults: defaults)
        settings.design = .split
        settings.liquidGlass = true
        #expect(settings.design == .liquid)
        #expect(AppSettings(defaults: defaults).liquidGlass)
        settings.liquidGlass = false
        #expect(settings.design == .split)
        #expect(!NotchDesign.wingmate.contains(.liquid))
    }

    /// Clear to tinted follows the wallpaper and stays readable; corners a step rounder (spec LG-3, LG-8).
    @Test func liquidGlassTintBlurAndCorners() {
        typealias Background = DesignBackground<Rectangle>
        #expect(abs(Background.liquidTint(wallpaper: 0.45, tinted: 0.5) - 0.45) < 0.0001)
        #expect(Background.liquidTint(wallpaper: 0.45, tinted: 0) < Background.liquidTint(wallpaper: 0.45, tinted: 1))
        #expect(Background.liquidTint(wallpaper: 0.1, tinted: 0) == 0.05)
        #expect(Background.liquidTint(wallpaper: 0.7, tinted: 1) == 0.85)
        #expect(abs(Background.liquidBlur(tinted: 0) - 0.2) < 0.0001)
        #expect(Background.liquidBlur(tinted: 1) == 1)
        #expect(AppleStyle.corner(12, liquid: true) == 16)
        #expect(AppleStyle.corner(8, liquid: true) == 10)
        #expect(AppleStyle.corner(12, liquid: false) == 12)
        #expect(AppleStyle.corner(20, liquid: true) == 20)
    }

    @Test func blurFollowsTheDesign() {
        #expect(DesignBackground<Rectangle>.blurOpacity(glass: false, isOpen: true, openOpacity: 1) == 0)
        #expect(abs(DesignBackground<Rectangle>.blurOpacity(glass: false, isOpen: true, openOpacity: 0.4) - 0.55) < 0.0001)
        #expect(DesignBackground<Rectangle>.blurOpacity(glass: true, isOpen: true, openOpacity: 1) > 0.5)
        #expect(DesignBackground<Rectangle>.blurOpacity(glass: true, isOpen: false, openOpacity: 1) == 0)
    }

    @Test @MainActor func externalDisplaysShowANotchByDefault() {
        let name = "DesignTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name) ?? .standard
        defaults.removePersistentDomain(forName: name)
        let settings = AppSettings(defaults: defaults)
        #expect(settings.externalStyle == .notch)
        settings.externalStyle = .pill
        #expect(AppSettings(defaults: defaults).externalStyle == .pill)
    }

    @MainActor @Test func panelOpacityStaysBetweenFortyAndHundredPercent() throws {
        let defaults = try #require(UserDefaults(suiteName: "DesignTests-\(UUID().uuidString)"))
        #expect(AppSettings(defaults: defaults).panelOpacity == 1)
        defaults.set(0.1, forKey: "panelOpacity")
        #expect(AppSettings(defaults: defaults).panelOpacity == 0.4)
        let settings = AppSettings(defaults: defaults)
        settings.panelOpacity = 0.7
        #expect(abs(AppSettings(defaults: defaults).panelOpacity - 0.7) < 0.0001)
    }

    @Test func theHexFieldTakesWholeColoursOnly() {
        #expect(AccentColorPicker.parse("#1e90ff") == "#1E90FF")
        #expect(AccentColorPicker.parse(" 1E90FF ") == "#1E90FF")
        #expect(AccentColorPicker.parse("#19F") == "#1199FF")
        #expect(AccentColorPicker.parse("#1E90") == nil)
        #expect(AccentColorPicker.parse("#GG0000") == nil)
    }

    @Test func aLightAccentIsDimmedForReadableText() {
        let yellow = NSColor(srgbRed: 1, green: 0.9, blue: 0.2, alpha: 1)
        let dimmed = AccentContrast.readable(yellow)
        #expect(abs(AccentContrast.luminance(dimmed) - AccentContrast.maxLuminance) < 0.01)
        let blue = NSColor(srgbRed: 0, green: 0.478, blue: 1, alpha: 1)
        #expect(AccentContrast.readable(blue) == blue)
    }
}

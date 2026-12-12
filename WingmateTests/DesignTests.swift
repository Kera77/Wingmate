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
        #expect(NotchDesign.allCases.map(\.title) == ["Black", "Liquid glass", "Black to glass", "Black over glass"])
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

    /// Glass at rest only where the closed notch is glass itself (spec D-57, D-63, D-64).
    @MainActor @Test func theNotchRestsInGlassOnlyWithLiquidGlass() {
        let look = DisplayLook.shared
        let kept = (look.externalDesign, look.glassPill)
        defer { (look.externalDesign, look.glassPill) = kept }
        look.externalDesign = nil
        look.glassPill = false
        #expect(look.restsInGlass(.glass, hasNotch: true, style: .notch))
        #expect(!look.restsInGlass(.split, hasNotch: true, style: .notch))
        #expect(!look.restsInGlass(.glass, hasNotch: false, style: .pill))
        look.glassPill = true
        #expect(look.restsInGlass(.glass, hasNotch: false, style: .pill))
        #expect(look.restsInGlass(.glass, hasNotch: false, style: .notch))
    }

    /// The menu bar panels are glass with every glass design, as their display has it (spec D-65).
    @MainActor @Test func menuBarPanelsAreGlassInTheGlassDesigns() {
        let look = DisplayLook.shared
        let kept = look.externalDesign
        defer { look.externalDesign = kept }
        look.externalDesign = .black
        #expect([.glass, .blend, .split].allSatisfy { look.popoverDesign($0, hasNotch: true) == .glass })
        #expect(look.popoverDesign(.black, hasNotch: true) == .black)
        #expect(look.popoverDesign(.glass, hasNotch: false) == .black)
    }
}

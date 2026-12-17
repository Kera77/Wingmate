import Foundation
import Testing
@testable import Wingmate

/// The modules in the middle of the pill (spec D-71…D-73, D-75).
struct PillModulesTests {
    @Test func theMiddleIsAsWideAsTheIcons() {
        #expect(PillModules.width(count: 0, notch: 186) == 186)
        #expect(PillModules.width(count: 6, notch: 186) == 180)
        #expect(PillModules.width(count: 10, notch: 186) == 292)
    }

    @Test func thePointerPicksTheNearestIcon() {
        for count in [1, 6, 7] {
            for index in 0..<count {
                let middle = PillModules.restingX(index, count: count)
                #expect(PillModules.index(at: middle + 13, count: count) == index)
                #expect(PillModules.index(at: middle - 13, count: count) == index)
            }
            #expect(PillModules.index(at: -500, count: count) == 0)
            #expect(PillModules.index(at: 500, count: count) == count - 1)
        }
        #expect(PillModules.index(at: 0, count: 0) == nil)
    }

    @Test func theModulesStepForwardUnderThePointer() {
        #expect(PillModules.brightness(3, pointed: nil, contrast: false) == 0.35)
        let row = (0..<6).map { PillModules.brightness($0, pointed: 2, contrast: false) }
        #expect(row == [0.58, 0.68, 1, 0.68, 0.58, 0.5])
        #expect((0..<6).allSatisfy { PillModules.brightness($0, pointed: 0, contrast: true) >= 0.6 })
    }

    /// The first icon lands 14 + 3 pt in from the panel's side, the others beside it.
    @Test func iconsFlyToTheTopRow() {
        func place(_ index: Int, selected: Int = 0, count: Int) -> CGFloat {
            PillModules.openX(index, selected: selected, count: count, notch: 186, side: 200)
        }
        #expect(place(0, count: 4) == CGFloat(-260))
        #expect(place(1, count: 4) - place(0, count: 4) == FeatureSwitcher.step)
        // Six do not fit: the row stands scrolled to the selected one, and the icons fly to where it shows them.
        #expect(place(0, selected: 5, count: 6) == CGFloat(-282))
        #expect(place(5, selected: 5, count: 6) == CGFloat(-112))
        #expect(!PillModules.fits(place(5, count: 6), notch: 186, side: 200))
        #expect(PillModules.fits(place(5, selected: 5, count: 6), notch: 186, side: 200))
    }
}

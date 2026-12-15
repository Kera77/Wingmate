import Foundation
import Testing
@testable import Wingmate

/// The modules in the middle of the pill (spec D-71…D-73).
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

    /// The first icon lands 14 + 3 pt in from the panel's side; none lands in the gap of the notch.
    @Test func iconsFlyToTheTopRow() {
        #expect(PillModules.openX(0, notch: 186, side: 200) == CGFloat(-260))
        #expect(PillModules.openX(1, notch: 186, side: 200) - PillModules.openX(0, notch: 186, side: 200) == FeatureSwitcher.step)
        #expect(PillModules.openX(20, notch: 186, side: 200) == CGFloat(-109))
    }
}

import CoreGraphics
import Testing
@testable import Wingmate

/// Spec B-18: a side that would cover the menu bar folds to a white line and opens on hover.
struct SideFoldsTests {
    private let notch = CGRect(x: 663, y: 950, width: 186, height: 32)

    @Test func rightRoomIsMeasuredFromTheFirstItemRightOfTheNotch() {
        let screen = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let snapshot = MenuBarSnapshot(statusItems: [
            CGRect(x: 500, y: 0, width: 30, height: 24),
            CGRect(x: 900, y: 0, width: 30, height: 24),
            CGRect(x: 1000, y: 0, width: 30, height: 24)
        ])
        let edge = MenuBarSpace.occupiedRightEdge(
            on: screen, screens: [screen], primaryMaxY: screen.maxY, notchMaxX: notch.maxX, snapshot: snapshot
        )
        #expect(edge == 900)
        #expect(MenuBarSpace.rightRoom(notchMaxX: notch.maxX, occupiedEdge: edge) == 900 - notch.maxX - MenuBarSpace.gap)
        #expect(MenuBarSpace.rightRoom(notchMaxX: notch.maxX, occupiedEdge: nil) == nil)
    }

    @Test func aSideThatDoesNotFitFoldsUnlessUnfolded() {
        let layout = IndicatorLayout(slotWidths: [46, 34], iconSlots: [0])
        let fits = SideFolds.make(layout: layout, leftRoom: 200, rightRoom: 200, leftUnfolded: false, rightUnfolded: false)
        #expect(fits == .none)
        let tight = SideFolds.make(layout: layout, leftRoom: 10, rightRoom: 10, leftUnfolded: false, rightUnfolded: false)
        #expect(tight == SideFolds(left: true, right: true))
        let open = SideFolds.make(layout: layout, leftRoom: 10, rightRoom: 10, leftUnfolded: true, rightUnfolded: true)
        #expect(open == .none)
        // No measurement: never folded.
        #expect(SideFolds.make(layout: layout, leftRoom: nil, rightRoom: nil, leftUnfolded: false, rightUnfolded: false) == .none)
    }

    @Test func aFoldedSideIsOnlyItsLineAndTakesNoHover() {
        var layout = IndicatorLayout(slotWidths: [46, 34], iconSlots: [0])
        let fullRight = layout.rightWidth
        layout.folds = SideFolds(left: true, right: true)
        #expect(layout.leftWidth == IndicatorLayout.foldHintWidth)
        #expect(layout.rightWidth == IndicatorLayout.foldHintWidth)
        #expect(layout.unfoldedRightWidth == fullRight)
        let right = CGPoint(x: notch.maxX + 20, y: notch.midY)
        let left = CGPoint(x: notch.minX - 5, y: notch.midY)
        #expect(layout.slot(at: right, notchRect: notch) == nil)
        #expect(layout.slot(at: left, notchRect: notch) == nil)
    }
}

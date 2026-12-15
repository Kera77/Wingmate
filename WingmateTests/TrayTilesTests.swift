import Foundation
import Testing
@testable import Wingmate

/// A clicked Tray tile grows sideways (spec FT-58).
struct TrayTilesTests {
    @Test func theWideTileTakesItsRoomFromItsRow() {
        // Five columns of 100, 8 apart; the third of the second row needs 40 more.
        let tiles = TrayTiles(in: 532, wide: 7, nameWidth: 132)
        #expect(tiles.count == 5)
        #expect(tiles.width == 100)
        #expect((0..<5).allSatisfy { tiles.width(at: $0) == 100 && tiles.shift(at: $0) == 0 })
        #expect(tiles.width(at: 7) == 140)
        #expect(tiles.width(at: 5) == 90)
        // Edge to edge without gaps or overlaps, inside the same row.
        var end: CGFloat = -8
        for index in 5..<10 {
            let start = CGFloat(index - 5) * 108 + tiles.shift(at: index)
            #expect(start == end + 8)
            end = start + tiles.width(at: index)
        }
        #expect(end == 532)
    }

    @Test func shortNamesAndLimits() {
        #expect(TrayTiles(in: 532, wide: 0, nameWidth: 90).width(at: 0) == 100)
        #expect(TrayTiles(in: 532, wide: 0, nameWidth: 900).width(at: 1) == TrayTiles.narrowest)
        #expect(TrayTiles(in: 100, wide: 0, nameWidth: 300).width(at: 0) == 100)
        #expect(TrayTiles.nameWidth("a.png") == 90)
        #expect(TrayTiles.nameWidth("Screenshot 2026-12-15 at 13.22.11 of the whole desk.png") > 90)
    }
}

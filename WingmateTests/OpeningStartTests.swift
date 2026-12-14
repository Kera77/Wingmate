import CoreGraphics
import Testing
@testable import Wingmate

struct OpeningStartTests {
    private let notch = CGRect(x: 800, y: 1080, width: 200, height: 32)

    @Test func theOpeningStartsUnderThePointerOnTheRow() {
        #expect(NotchController.openingStart(pointer: CGPoint(x: 900, y: 1100), notch: notch, openWidth: 700) == 0)
        #expect(NotchController.openingStart(pointer: CGPoint(x: 760.4, y: 1100), notch: notch, openWidth: 700) == -140)
        // Never further out than the open panel reaches.
        #expect(NotchController.openingStart(pointer: CGPoint(x: 1240, y: 1100), notch: notch, openWidth: 700) == 250)
    }

    @Test func aPointerAwayFromTheRowStartsItInTheMiddle() {
        #expect(NotchController.openingStart(pointer: CGPoint(x: 700, y: 500), notch: notch, openWidth: 700) == 0)
        #expect(NotchController.openingStart(pointer: CGPoint(x: 2400, y: 1100), notch: notch, openWidth: 700) == 0)
    }
}

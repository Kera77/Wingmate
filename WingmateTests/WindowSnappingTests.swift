import CoreGraphics
import Testing
@testable import Wingmate

/// Window snapping's places (spec WS-2…WS-4).
struct WindowSnappingTests {
    private let screen = CGRect(x: 0, y: 25, width: 1200, height: 800)

    @Test func halvesCycleThroughSizes() {
        let current = CGRect(x: 100, y: 100, width: 300, height: 300)
        #expect(WindowSnapping.frame(for: .leftHalf, in: screen, current: current) == CGRect(x: 0, y: 25, width: 600, height: 800))
        #expect(WindowSnapping.frame(for: .leftHalf, in: screen, current: current, step: 1).width == 800)
        let third = WindowSnapping.frame(for: .rightHalf, in: screen, current: current, step: 2)
        #expect(third == CGRect(x: 800, y: 25, width: 400, height: 800))
        #expect(WindowSnapping.frame(for: .bottomRight, in: screen, current: current) == CGRect(x: 600, y: 425, width: 600, height: 400))
        #expect(WindowSnapping.frame(for: .center, in: screen, current: current) == CGRect(x: 450, y: 275, width: 300, height: 300))
        let filled = WindowSnapping.frame(for: .maximize, in: screen, current: current, gap: 10)
        #expect(filled == CGRect(x: 5, y: 30, width: 1190, height: 790))
    }

    @Test func edges() {
        let full = CGRect(x: 0, y: 0, width: 1200, height: 825)
        #expect(WindowSnapping.edgeAction(at: CGPoint(x: 0, y: 400), screen: full) == .leftHalf)
        #expect(WindowSnapping.edgeAction(at: CGPoint(x: 1199, y: 10), screen: full) == .topRight)
        #expect(WindowSnapping.edgeAction(at: CGPoint(x: 600, y: 1), screen: full) == .maximize)
        #expect(WindowSnapping.edgeAction(at: CGPoint(x: 600, y: 400), screen: full) == nil)
    }

    @Test func otherDisplayKeepsTheShare() {
        let moved = WindowSnapping.moved(CGRect(x: 0, y: 25, width: 600, height: 800), from: screen,
                                         to: CGRect(x: 1200, y: 0, width: 2400, height: 1600))
        #expect(moved == CGRect(x: 1200, y: 0, width: 1200, height: 1600))
    }
}

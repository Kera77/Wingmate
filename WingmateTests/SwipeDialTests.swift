import CoreGraphics
import Testing
@testable import Wingmate

struct SwipeDialTests {
    private let all: (SwipeDial.Slot) -> Bool = { _ in true }

    private func run(_ moves: [(CGFloat, CGFloat)], lift: Bool = false, has: (SwipeDial.Slot) -> Bool) -> [SwipeDial.Step] {
        var dial = SwipeDial()
        var steps: [SwipeDial.Step] = []
        for (index, move) in moves.enumerated() {
            let step = dial.handle(.init(right: move.0, down: move.1, began: index == 0, time: Double(index) * 0.02), has: has)
            if let step { steps.append(step) }
        }
        if lift, let step = dial.handle(.init(right: 0, down: 0, began: false, ended: true, time: 1), has: has) {
            steps.append(step)
        }
        return steps
    }

    @Test func eachDirectionOpensItsSlotOnLiftingTheFingers() {
        #expect(run([(0, 10), (0, 12)], lift: true, has: all) == [.aim(.down), .open(.down)])
        // A diagonal has one module: it opens at once (spec N-56).
        #expect(run([(10, 10), (10, 10)], lift: true, has: all) == [.open(.downRight)])
        #expect(run([(-10, 10), (-10, 10)], lift: true, has: all) == [.open(.downLeft)])
        #expect(run([(-30, 0), (-80, 0)], lift: true, has: all) == [.aim(.leftShort), .aim(.leftLong), .open(.leftLong)])
        #expect(run([(30, 0)], lift: true, has: all) == [.aim(.rightShort), .open(.rightShort)])
        // Nothing opens while the fingers stay on the trackpad.
        #expect(run([(30, 0), (80, 0)], has: all) == [.aim(.rightShort), .aim(.rightLong)])
    }

    @Test func oneModuleThatWayOpensAtOnce() {
        #expect(run([(0, 25)], has: { $0 != .downLong }) == [.open(.down)])
        #expect(run([(30, 0)], has: { $0 == .rightShort || $0 == .down }) == [.open(.rightShort)])
    }

    @Test func aLongSwipeDownPicksItsModule() {
        // Sideways long is not long enough down (spec N-60).
        #expect(run([(0, 30), (0, 270)], lift: true, has: all) == [.aim(.down), .open(.down)])
        #expect(run([(0, 30), (0, 300)], lift: true, has: all) == [.aim(.down), .aim(.downLong), .open(.downLong)])
        #expect(run([(0, 30), (0, 300), (0, -40)], lift: true, has: all) == [.aim(.down), .aim(.downLong), .aim(.down), .open(.down)])
    }

    @Test func theLockedDirectionNeverWandersToAnother() {
        // Locked to the right, a later move down-left still stays on the right's modules.
        #expect(run([(25, 0), (0, 60)], lift: true, has: all) == [.aim(.rightShort), .open(.rightShort)])
        // Without a long module the short one stays picked.
        #expect(run([(30, 0), (90, 0)], lift: true, has: { $0 != .rightLong }) == [.aim(.rightShort), .open(.rightShort)])
    }

    @Test func pullingBackStepsInAndThenDropsThePick() {
        #expect(run([(100, 0), (-30, 0), (-65, 0)], lift: true, has: all) == [.aim(.rightLong), .aim(.rightShort), .aim(nil), .cancel])
        #expect(run([(0, 25), (0, -20)], lift: true, has: all) == [.aim(.down), .aim(nil), .cancel])
        // Pushed forward again, the pick comes back.
        #expect(run([(0, 25), (0, -20), (0, 20)], lift: true, has: all) == [.aim(.down), .aim(nil), .aim(.down), .open(.down)])
    }

    /// Sideways, back through the start to the other side, the other side picks; let go at the start, nothing (spec N-52).
    @Test func sidewaysCrossesToTheOtherSide() {
        #expect(run([(-30, 0), (30, 0), (50, 0)], lift: true, has: all)
            == [.aim(.leftShort), .aim(nil), .aim(.rightShort), .open(.rightShort)])
        #expect(run([(-30, 0), (30, 0)], lift: true, has: all) == [.aim(.leftShort), .aim(nil), .cancel])
    }

    /// Back at the start, about 45 pt either way picks nothing (spec N-54).
    @Test func theMiddleIsWide() {
        #expect(run([(-30, 0), (30, 0), (40, 0)], lift: true, has: all) == [.aim(.leftShort), .aim(nil), .cancel])
        #expect(run([(-30, 0), (30, 0), (-40, 0)], lift: true, has: all) == [.aim(.leftShort), .aim(nil), .cancel])
        #expect(run([(-30, 0), (30, 0), (-50, 0)], lift: true, has: all)
            == [.aim(.leftShort), .aim(nil), .aim(.leftShort), .open(.leftShort)])
    }

    /// The settings list every slot but down, left then right, short to longest (spec N-55).
    @Test func settingsOrderHasEverySlotButDown() {
        #expect(Set(SwipeDial.Slot.settingsOrder) == Set(SwipeDial.Slot.allCases.filter { $0 != .down }))
        #expect(SwipeDial.Slot.settingsOrder.prefix(3) == [.leftShort, .leftLong, .leftFar])
    }

    /// The longest swipe picks the third module, or falls back to the long one (spec N-55).
    @Test func aThirdModuleSideways() {
        #expect(run([(30, 0), (80, 0), (80, 0)], has: all) == [.aim(.rightShort), .aim(.rightLong), .aim(.rightFar)])
        #expect(run([(-200, 0)], has: { $0 != .leftFar }) == [.aim(.leftLong)])
    }

    @Test func pullingUpOrAnEmptySlotOpensNothing() {
        #expect(run([(0, -30)], has: all) == [.cancel])
        #expect(run([(30, 30)], lift: true, has: { $0 == .down }) == [.cancel])
        #expect(run([(5, 5)], lift: true, has: all) == [.cancel])
    }
}

import CoreGraphics
import Foundation

/// Which module a swipe over the closed notch opens, by its direction and length, on lifting the fingers (spec N-47…N-49).
/// Pure, so it can be tested.
struct SwipeDial {
    enum Slot: String, CaseIterable, Identifiable, Sendable {
        case leftLong, leftShort, downLeft, down, downRight, rightShort, rightLong

        var id: String { rawValue }

        var title: String {
            switch self {
            case .leftShort: "Left (short)"
            case .leftLong: "Left (long)"
            case .downLeft: "Down-left"
            case .down: "Down"
            case .downRight: "Down-right"
            case .rightShort: "Right (short)"
            case .rightLong: "Right (long)"
            }
        }

        var direction: Direction {
            switch self {
            case .leftLong, .leftShort: .left
            case .downLeft: .downLeft
            case .down: .down
            case .downRight: .downRight
            case .rightShort, .rightLong: .right
            }
        }
    }

    /// Locked once the swipe has gone far enough (spec N-48).
    enum Direction: Sendable {
        case left, downLeft, down, downRight, right
    }

    enum Step: Equatable {
        /// The slot the fingers point at now; nil hides the aim.
        case aim(Slot?)
        case open(Slot)
        /// Pulled back up, or let go on nothing: the dial goes away.
        case cancel
    }

    static let decide: CGFloat = 20
    static let long: CGFloat = 90
    /// Pulled back under this, the pick goes (spec N-48).
    static let release: CGFloat = 10

    private var right: CGFloat = 0
    private var down: CGFloat = 0
    private var done = false
    /// Set once the swipe has gone far enough (spec N-48).
    private(set) var direction: Direction?
    private var aimed: Slot?
    private var lastTime: TimeInterval = -.infinity

    /// One scroll event of the swipe.
    struct Move {
        /// Finger movement, positive to the right and down whatever "natural scrolling" says.
        var right: CGFloat
        var down: CGFloat
        /// The event starts a gesture; nil for events without a phase (a wheel).
        var began: Bool?
        /// The fingers were lifted.
        var ended = false
        var isMomentum = false
        var time: TimeInterval
    }

    /// - Parameter has: whether a module is set for the slot (down always is).
    mutating func handle(_ move: Move, has: (Slot) -> Bool) -> Step? {
        guard !move.isMomentum else { return nil }
        let began = move.began
        if began == true || (began == nil && move.time - lastTime > RevealSwipe.wheelGap) {
            (right, down, done, direction, aimed) = (0, 0, false, nil, nil)
        }
        lastTime = move.time
        guard !done else { return nil }
        if move.ended {
            done = true
            guard let aimed, has(aimed) else { return .cancel }
            return .open(aimed)
        }
        right += move.right
        down += move.down
        guard let locked = direction ?? lock() else { return done ? .cancel : nil }
        let slot = Self.slot(in: locked, progress: Self.progress(right: right, down: down, toward: locked), has: has)
        // Every slot waits for the lift (spec N-49); a wheel has none.
        guard began == nil, let slot else { return change(to: slot) }
        done = true
        return .open(slot)
    }

    /// The direction, once the swipe has gone far enough; pulled up first, nothing opens (spec N-47, N-48).
    private mutating func lock() -> Direction? {
        guard hypot(right, down) >= Self.decide else { return nil }
        let angle = atan2(Double(right), Double(down)) * 180 / .pi
        guard abs(angle) <= 135 else {
            done = true
            return nil
        }
        direction = Self.direction(angle: angle)
        return direction
    }

    private mutating func change(to slot: Slot?) -> Step? {
        guard slot != aimed else { return nil }
        aimed = slot
        return .aim(slot)
    }

    static func direction(angle: Double) -> Direction {
        switch angle {
        case -22.5...22.5: .down
        case 22.5...67.5: .downRight
        case -67.5 ..< -22.5: .downLeft
        case 67.5...: .right
        default: .left
        }
    }

    /// How far the fingers went along the locked direction; pulling back lowers it (spec N-48).
    static func progress(right: CGFloat, down: CGFloat, toward direction: Direction) -> CGFloat {
        switch direction {
        case .left: -right
        case .right: right
        case .down: down
        case .downLeft: (down - right) / 2.squareRoot()
        case .downRight: (down + right) / 2.squareRoot()
        }
    }

    /// Only the slots of the locked direction; sideways the length picks the short or the long one,
    /// and pulled back near the start none is picked (spec N-48).
    static func slot(in direction: Direction, progress: CGFloat, has: (Slot) -> Bool) -> Slot? {
        guard progress >= release else { return nil }
        let slots: [Slot] = switch direction {
        case .left: progress >= long ? [.leftLong, .leftShort] : [.leftShort]
        case .right: progress >= long ? [.rightLong, .rightShort] : [.rightShort]
        case .downLeft: [.downLeft]
        case .down: [.down]
        case .downRight: [.downRight]
        }
        return slots.first(where: has)
    }
}

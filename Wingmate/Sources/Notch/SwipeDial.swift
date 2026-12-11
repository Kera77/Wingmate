import CoreGraphics
import Foundation

/// Which module a swipe over the closed notch opens, by its direction and length, on lifting the fingers (spec N-47…N-49).
/// Pure, so it can be tested.
struct SwipeDial {
    enum Slot: String, CaseIterable, Identifiable, Sendable {
        case leftFar, leftLong, leftShort, downLeft, down, downLong, downRight, rightShort, rightLong, rightFar

        var id: String { rawValue }

        /// The settings' order: left short to longest, right the same, then the diagonals and the long down (spec N-55, N-57).
        static let settingsOrder: [Slot] = [
            .leftShort, .leftLong, .leftFar, .rightShort, .rightLong, .rightFar, .downLeft, .downRight, .downLong
        ]

        var title: String {
            switch self {
            case .leftShort: "Left (short)"
            case .leftLong: "Left (long)"
            case .leftFar: "Left (longest)"
            case .downLeft: "Down-left"
            case .down: "Down"
            case .downLong: "Down (long)"
            case .downRight: "Down-right"
            case .rightShort: "Right (short)"
            case .rightLong: "Right (long)"
            case .rightFar: "Right (longest)"
            }
        }

        var direction: Direction {
            switch self {
            case .leftFar, .leftLong, .leftShort: .left
            case .downLeft: .downLeft
            case .down, .downLong: .down
            case .downRight: .downRight
            case .rightShort, .rightLong, .rightFar: .right
            }
        }
    }

    /// Locked once the swipe has gone far enough (spec N-48).
    enum Direction: Sendable {
        case left, downLeft, down, downRight, right

        /// Sideways the swipe may cross the start to the other side (spec N-52).
        var opposite: Direction? {
            switch self {
            case .left: .right
            case .right: .left
            default: nil
            }
        }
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
    /// Down needs a much longer swipe for its long module (spec N-59).
    static let longDown: CGFloat = 160
    /// The third module sideways (spec N-55).
    static let far: CGFloat = 170
    /// Back near the start sideways, nothing is picked this far either way (spec N-54).
    static let middle: CGFloat = 45
    /// Pulled back under this, the pick goes (spec N-48).
    static let release: CGFloat = 10

    private var right: CGFloat = 0
    private var down: CGFloat = 0
    /// The swipe has opened, been cancelled or been pulled up: its later events change nothing (spec N-58).
    private(set) var done = false
    /// Set once the swipe has gone far enough (spec N-48).
    private(set) var direction: Direction?
    private var aimed: Slot?
    /// Pulled back near the start sideways: the wide middle holds until left (spec N-54).
    private(set) var centred = false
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
            (right, down, done, direction, aimed, centred) = (0, 0, false, nil, nil, false)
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
        guard var locked = direction ?? lock() else { return done ? .cancel : nil }
        var progress = Self.progress(right: right, down: down, toward: locked)
        if inMiddle(&locked, progress: &progress) { return change(to: nil) }
        let slot = Self.slot(in: locked, progress: progress, has: has)
        // Every slot waits for the lift (spec N-49), a wheel has none; a direction with one module opens at once (spec N-56).
        guard began == nil || Self.slots(of: locked).filter(has).count == 1, let slot else { return change(to: slot) }
        done = true
        return .open(slot)
    }

    /// Sideways, back near the start: the wide middle picks nothing; carried on past it, the other
    /// side takes over (spec N-52, N-54).
    private mutating func inMiddle(_ locked: inout Direction, progress: inout CGFloat) -> Bool {
        guard let other = locked.opposite else { return false }
        if progress < Self.release { centred = true }
        if centred, progress <= -Self.middle {
            direction = other
            locked = other
            progress = -progress
        }
        if centred, progress < Self.middle { return true }
        centred = false
        return false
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
        case .left: progress >= far ? [.leftFar, .leftLong, .leftShort] : progress >= long ? [.leftLong, .leftShort] : [.leftShort]
        case .right: progress >= far ? [.rightFar, .rightLong, .rightShort] : progress >= long ? [.rightLong, .rightShort] : [.rightShort]
        case .downLeft: [.downLeft]
        case .down: progress >= longDown ? [.downLong, .down] : [.down]
        case .downRight: [.downRight]
        }
        return slots.first(where: has)
    }

    /// Every slot of a direction (spec N-56).
    static func slots(of direction: Direction) -> [Slot] {
        Slot.allCases.filter { $0.direction == direction }
    }
}

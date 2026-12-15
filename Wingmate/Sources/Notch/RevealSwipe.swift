import CoreGraphics
import Foundation
import Observation

/// A swipe down (two fingers on a trackpad, a flick on a Magic Mouse, a wheel turn) or up over
/// the closed notch's row, once per gesture (spec DS-2). Pure, so it can be tested.
struct RevealSwipe {
    enum Direction: Equatable {
        /// Down: open the drop-down.
        case open
        /// Up: close it.
        case close
    }

    var threshold: CGFloat = 20
    static let dominance: CGFloat = 2
    /// Events without a gesture phase (a wheel) further apart than this start a new gesture.
    static let wheelGap: TimeInterval = 0.3

    init(threshold: CGFloat = 20) { self.threshold = threshold }

    private var down: CGFloat = 0
    private var across: CGFloat = 0
    private var fired = false
    private var lastTime: TimeInterval = -.infinity

    /// - Parameters:
    ///   - fingerDown: positive = fingers (or the wheel) moved down, whatever "natural scrolling" says.
    ///   - began: the event starts a gesture; nil for events without a phase.
    mutating func handle(fingerDown: CGFloat, across deltaX: CGFloat, began: Bool?, isMomentum: Bool, time: TimeInterval) -> Direction? {
        guard !isMomentum else { return nil }
        if began == true || (began == nil && time - lastTime > Self.wheelGap) {
            down = 0
            across = 0
            fired = false
        }
        lastTime = time
        down += fingerDown
        across += abs(deltaX)
        guard !fired, abs(down) >= threshold, abs(down) >= across * Self.dominance else { return nil }
        fired = true
        return down > 0 ? .open : .close
    }
}

/// The swipe being gathered over a notification under the notch (spec DS-4) or over the notch itself (spec N-35).
@MainActor
@Observable
final class DropdownReveal {
    @ObservationIgnored var swipe = RevealSwipe()
    /// Opens at the start of the swipe (spec N-37).
    @ObservationIgnored var opening = RevealSwipe(threshold: 8)
    /// The closed notch grows a little under the pointer: a swipe down opens it (spec N-35).
    var hintsOpening = false
    /// For one frame before opening: the closed notch at the hardware notch's size, in the middle,
    /// so the panel spreads from there to both sides at once (spec N-43).
    var opensFromNotch = false
    /// Where that notch-sized start stands: under the pointer that opened it, else in the middle (spec N-68).
    var opensAt: CGFloat = 0
    /// The pill's icons are on their way to the top row, which waits for them (spec D-73).
    var modulesFly = false
    @ObservationIgnored var flight: UUID?
    /// The hovered drop-down's module is built unseen, so a pinch or click opens it at once (spec N-40).
    var prebuilds = false
    /// The modules either side of the shown one are built too (spec N-16, RF-22).
    var buildsNeighbours = false
    /// A swipe up closed the notch under the pointer: no opening by itself until it leaves (spec N-36).
    @ObservationIgnored var closedBySwipe = false
    /// The current swipe up may close the notch, and when a list last took the scrolling (spec N-36).
    @ObservationIgnored var mayClose = false
    @ObservationIgnored var lastScrolled: TimeInterval = -.infinity
    /// The swipe's direction over the closed notch picks the module (spec N-47…N-50).
    @ObservationIgnored var dial = SwipeDial()
    var dialAim: SwipeDial.Slot?
    /// The locked direction whose icons show, also when pulled back to no pick (spec N-48, N-50).
    var dialDirection: SwipeDial.Direction?
    /// The current gesture began over a list that still scrolls down (spec N-45).
    @ObservationIgnored var listScrolls = false
}

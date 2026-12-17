import Foundation
import SwiftUI
import Testing
@testable import Wingmate

struct SwipeDetectorTests {
    @Test func fingersLeftMeansNext() {
        var detector = SwipeDetector()
        #expect(detector.handle(phase: .began, isMomentum: false, fingerDeltaX: -10, deltaY: 0) == nil)
        #expect(detector.handle(phase: .changed, isMomentum: false, fingerDeltaX: -25, deltaY: 1) == .next)
    }

    @Test func fingersRightMeansPrevious() {
        var detector = SwipeDetector()
        _ = detector.handle(phase: .began, isMomentum: false, fingerDeltaX: 12, deltaY: 0)
        #expect(detector.handle(phase: .changed, isMomentum: false, fingerDeltaX: 20, deltaY: 0) == .previous)
    }

    @Test func firesOnlyOncePerGesture() {
        var detector = SwipeDetector()
        _ = detector.handle(phase: .began, isMomentum: false, fingerDeltaX: -40, deltaY: 0)
        #expect(detector.handle(phase: .changed, isMomentum: false, fingerDeltaX: -40, deltaY: 0) == nil)
        _ = detector.handle(phase: .ended, isMomentum: false, fingerDeltaX: 0, deltaY: 0)
        #expect(detector.handle(phase: .began, isMomentum: false, fingerDeltaX: -40, deltaY: 0) == .next)
    }

    @Test func verticalScrollIsIgnored() {
        var detector = SwipeDetector()
        _ = detector.handle(phase: .began, isMomentum: false, fingerDeltaX: 5, deltaY: 30)
        #expect(detector.handle(phase: .changed, isMomentum: false, fingerDeltaX: 30, deltaY: 60) == nil)
        #expect(!detector.isHorizontalGesture)
    }

    @Test func momentumAndWheelEventsAreIgnored() {
        var detector = SwipeDetector()
        #expect(detector.handle(phase: .none, isMomentum: false, fingerDeltaX: -100, deltaY: 0) == nil)
        #expect(detector.handle(phase: .changed, isMomentum: true, fingerDeltaX: -100, deltaY: 0) == nil)
    }

    /// Spec N-10: only the left/right dock swipe counts, with its phases.
    @MainActor @Test func theSpaceSwipeIsRecognised() {
        #expect(SpaceSwipe.isSpaceSwipe(type: 30, hidType: 23, motion: 1))
        // Up and down are Mission Control and App Exposé.
        #expect(!SpaceSwipe.isSpaceSwipe(type: 30, hidType: 23, motion: 2))
        #expect(!SpaceSwipe.isSpaceSwipe(type: 29, hidType: 23, motion: 1))
        #expect(!SpaceSwipe.isSpaceSwipe(type: 30, hidType: 6, motion: 1))
        #expect(SpaceSwipe.phase(fromRaw: 1) == .began)
        #expect(SpaceSwipe.phase(fromRaw: 2) == .changed)
        #expect(SpaceSwipe.phase(fromRaw: 4) == .ended)
        #expect(SpaceSwipe.phase(fromRaw: 8) == .ended)
        #expect(SpaceSwipe.phase(fromRaw: 0) == nil)
    }
}

struct VerticalSwipeTests {
    @Test func swipeUpFiresOnce() {
        var swipe = VerticalSwipe()
        let result1 = swipe.handle(phase: .began, fingerUp: 10, deltaX: 0)
        #expect(!result1)
        let result2 = swipe.handle(phase: .changed, fingerUp: 25, deltaX: 2)
        #expect(result2)
        let result3 = swipe.handle(phase: .changed, fingerUp: 40, deltaX: 0)
        #expect(!result3)
        let result4 = swipe.handle(phase: .ended, fingerUp: 0, deltaX: 0)
        #expect(!result4)
    }

    @Test func downOrSidewaysDoesNothing() {
        var swipe = VerticalSwipe()
        _ = swipe.handle(phase: .began, fingerUp: -10, deltaX: 0)
        let result5 = swipe.handle(phase: .changed, fingerUp: -40, deltaX: 0)
        #expect(!result5)
        var sideways = VerticalSwipe()
        _ = sideways.handle(phase: .began, fingerUp: 5, deltaX: 30)
        let result6 = sideways.handle(phase: .changed, fingerUp: 30, deltaX: 40)
        #expect(!result6)
        let result7 = sideways.handle(phase: .none, fingerUp: 100, deltaX: 0)
        #expect(!result7)
    }
}

struct StepQueueTests {
    @Test func letsStepsThroughOneAtATime() {
        var queue = StepQueue(maxPending: 5)
        let start = Date()
        queue.add(3)
        #expect(queue.next(now: start) == 1)
        #expect(queue.next(now: start.addingTimeInterval(0.03)) == 0)
        #expect(queue.next(now: start.addingTimeInterval(0.15)) == 1)
        #expect(queue.next(now: start.addingTimeInterval(0.32)) == 1)
        #expect(queue.next(now: start.addingTimeInterval(0.60)) == 0)
    }

    @Test func aStrongFlickIsCappedAndFaster() {
        var queue = StepQueue(maxPending: 5)
        queue.add(12)
        #expect(queue.pending == 5)
        #expect(StepQueue.interval(pending: 5) < StepQueue.interval(pending: 1))
        #expect(StepQueue.interval(pending: 5) >= StepQueue.fastest)
    }

    @Test func turningBackDropsTheWaitingSteps() {
        var queue = StepQueue()
        queue.add(3)
        queue.add(-1)
        #expect(queue.pending == -1)
    }

    @Test func momentumCountsLessForTheModuleStepper() {
        var stepper = DayStepper(stepWidth: 80, momentumScale: 0.5)
        _ = stepper.handle(phase: .began, isMomentum: false, fingerDeltaX: 0, deltaY: 0)
        #expect(stepper.handle(phase: .none, isMomentum: true, fingerDeltaX: -120, deltaY: 0) == 0)
        #expect(stepper.handle(phase: .none, isMomentum: true, fingerDeltaX: -40, deltaY: 0) == 1)
    }
}

struct FlickTrackerTests {
    @Test func aFastReleaseIsAFlickTowardsTheEnd() {
        var tracker = FlickTracker()
        tracker.add(fingerDeltaX: -40, deltaY: 0, at: 1.00)
        tracker.add(fingerDeltaX: -50, deltaY: 2, at: 1.04)
        tracker.add(fingerDeltaX: -45, deltaY: 0, at: 1.08)
        #expect(tracker.flick(at: 1.09) == 1)
    }

    @Test func fingersMovingRightFlickTowardsTheStart() {
        var tracker = FlickTracker()
        tracker.add(fingerDeltaX: 60, deltaY: 0, at: 2.00)
        tracker.add(fingerDeltaX: 60, deltaY: 0, at: 2.05)
        #expect(tracker.flick(at: 2.06) == -1)
    }

    @Test func aSlowDragOrAPauseBeforeLettingGoIsNoFlick() {
        var slow = FlickTracker()
        slow.add(fingerDeltaX: -10, deltaY: 0, at: 1.00)
        slow.add(fingerDeltaX: -10, deltaY: 0, at: 1.05)
        #expect(slow.flick(at: 1.06) == nil)
        var paused = FlickTracker()
        paused.add(fingerDeltaX: -100, deltaY: 0, at: 1.00)
        #expect(paused.flick(at: 1.30) == nil)
    }

    @Test func aMostlyVerticalMoveIsNoFlick() {
        var tracker = FlickTracker()
        tracker.add(fingerDeltaX: -90, deltaY: 120, at: 1.00)
        #expect(tracker.flick(at: 1.01) == nil)
    }
}

struct GlassAccentTests {
    @Test func defaultStrengthKeepsTheEarlierShares() {
        #expect(GlassFill<Rectangle>.accent(blend: true, strength: 0.5).share == 0.35)
        #expect(GlassFill<Rectangle>.accent(blend: false, strength: 0.5).share == 0.18)
        #expect(GlassFill<Rectangle>.accent(blend: false, strength: 0.5).wash == 0)
        #expect(GlassFill<Rectangle>.accent(blend: true, strength: 1).wash > GlassFill<Rectangle>.accent(blend: true, strength: 0.5).wash)
    }
}

/// The Space swipe read from the trackpad, and the session icon beside the ring (spec N-39, CS-31, CS-32).
@MainActor
struct SpaceSwipeAndSessionGlanceTests {
    @Test func onlyAClearlySidewaysMoveIsASpaceSwipe() {
        #expect(SpaceSwipe.isSideways(across: 0.07, along: 0.01, distance: 0.06))
        #expect(SpaceSwipe.isSideways(across: -0.07, along: 0.01, distance: 0.06))
        #expect(!SpaceSwipe.isSideways(across: 0.03, along: 0, distance: 0.06))
        #expect(!SpaceSwipe.isSideways(across: 0.07, along: 0.09, distance: 0.06))
    }

    @Test func theSystemFingerCountComesFromTheTrackpadSettings() throws {
        let defaults = try #require(UserDefaults(suiteName: "wingmate.tests.trackpad"))
        defaults.removePersistentDomain(forName: "wingmate.tests.trackpad")
        #expect(SpaceSwipe.systemFingers(defaults) == 0)
        defaults.set(2, forKey: "TrackpadThreeFingerHorizSwipeGesture")
        #expect(SpaceSwipe.systemFingers(defaults) == 3)
        defaults.set(2, forKey: "TrackpadFourFingerHorizSwipeGesture")
        #expect(SpaceSwipe.systemFingers(defaults) == 4)
        // Mission Control's own count, and none with its gesture off (spec N-71).
        #expect(SpaceSwipe.missionControlFingers(defaults, dock: defaults) == 0)
        defaults.set(2, forKey: "TrackpadThreeFingerVertSwipeGesture")
        #expect(SpaceSwipe.missionControlFingers(defaults, dock: defaults) == 3)
        defaults.set(false, forKey: "showMissionControlGestureEnabled")
        #expect(SpaceSwipe.missionControlFingers(defaults, dock: defaults) == 0)
        defaults.removePersistentDomain(forName: "wingmate.tests.trackpad")
    }

    @Test func theSessionIconUnfoldsItsTextOnHover() {
        let now = Date()
        let session = ClaudeSession(id: "a", project: "Wingmate", state: .working, since: now, lastEvent: now)
        let folded = IndicatorLayout.sessionGlanceWidth([session], now: now)
        #expect(folded == IndicatorLayout.iconSegmentWidth + 2)
        #expect(IndicatorLayout.sessionGlanceWidth([session], unfolded: true, now: now) > folded + 20)
        let items = IndicatorItem.unfoldingUsage([.sessions([session])], hovered: 0, wings: false)
        #expect(items == [.sessions([session], unfolded: true)])
        // A Codex deploy gets its own ring after the session's (spec CL-27).
        let codex = DeployProgress(project: "Other", started: now, updated: now)
        #expect(IndicatorLayout.sessionGlanceWidth([session], codex: codex, now: now) == folded + IndicatorLayout.iconSegmentWidth)
        #expect(IndicatorItem.items(meetings: [], usage: nil, codexDeploy: codex) == [.sessions([], codex: codex)])
    }

    @Test func theSessionsTextStaysInsideItsFrame() {
        // The unfolded text gets the frame's round end after it (spec CL-33).
        let now = Date()
        let session = ClaudeSession(id: "a", project: "Wingmate", state: .working, since: now, lastEvent: now)
        let text = IndicatorLayout.textWidth(session.state.title, size: SessionGlanceCapsule.textSize, weight: .semibold)
        let width = IndicatorLayout.sessionGlanceWidth([session], unfolded: true, now: now)
        #expect(width >= IndicatorLayout.iconSegmentWidth + 2 + text + SessionGlanceCapsule.textEnd)
        // The usage unfolds beside a session too.
        let limits = [UsageLimit(id: "five_hour", title: "Session", utilization: 82, resetsAt: nil)]
        let items = IndicatorItem.unfoldingUsage([.usage(limits), .sessions([session])], hovered: 0, wings: true)
        #expect(items[0] == .usage(limits, unfolded: true))
    }

    @Test func theSessionsComeOutFromBehindTheUsage() {
        // The first session starts at the usage's line, its frame as wide as what it holds (spec CL-57).
        let now = Date()
        let session = ClaudeSession(id: "a", project: "Wingmate", state: .working, since: now, lastEvent: now)
        let usage = IndicatorItem.usage([UsageLimit(id: "five_hour", title: "Session", utilization: 42, resetsAt: nil)])
        let alone = IndicatorLayout.slotWidths([.sessions([session])])[0]
        let joined = IndicatorLayout.slotWidths([usage, .sessions([session])])
        #expect(joined == [IndicatorLayout.ringSlotWidth, alone - IndicatorLayout.usageJoin - 1])
        // The usage unfolded: the sessions stand apart, closed on the left.
        guard case .usage(let limits, _) = usage else { return #expect(Bool(false)) }
        #expect(IndicatorLayout.slotWidths([.usage(limits, unfolded: true), .sessions([session])])[1] == alone)
        // A long deploy is wider, and as wide at step 9 as at step 10.
        var deploy = DeployProgress(project: "W", started: now, updated: now)
        deploy.stepNames = (1...3).map { "Step \($0)" }
        deploy.step = 2
        let short = IndicatorLayout.segmentWidth(.init(deploy: deploy), now: now)
        deploy.stepNames = (1...12).map { "Step \($0)" }
        deploy.step = 9
        let nine = IndicatorLayout.segmentWidth(.init(deploy: deploy), now: now)
        deploy.step = 10
        #expect(short > IndicatorLayout.iconSegmentWidth && nine > short)
        #expect(IndicatorLayout.segmentWidth(.init(deploy: deploy), now: now) == nine)
        // Many steps' arc reaches past the half circle; few stay on it.
        #expect(DeployDots.overhang(count: 3, radius: 10) == 0 && DeployDots.overhang(count: 12, radius: 10) > 0)
    }

    @Test func deployDotsRunDownTheRightHalfApart() {
        // Top to bottom on the right, a gap between any two; many steps reach past the half (spec CL-31).
        for count in [1, 3, 7, 8, 12, 20] {
            let marks = DeployDots.marks(count: count, radius: 10, thickness: 3)
            #expect(marks.count == count)
            #expect(marks.allSatisfy { abs($0.middle) < .pi && $0.thickness >= 1 })
            for (upper, lower) in zip(marks, marks.dropFirst()) {
                #expect(lower.middle - upper.middle - (upper.length + lower.length) / 2 >= Double(DeployDots.gap / 10) - 0.0001)
            }
        }
        #expect(DeployDots.marks(count: 3, radius: 10, thickness: 3).allSatisfy { $0.length > 0.3 })
        #expect(DeployDots.marks(count: 8, radius: 10, thickness: 3).allSatisfy { abs($0.middle) < .pi * 2 / 3 && $0.thickness > 2.99 })
        let now = Date()
        var deploy = DeployProgress(project: "W", started: now, updated: now)
        #expect(DeployDots.isShown(deploy, now: now, seen: false))
        deploy.finished = now
        #expect(DeployDots.isShown(deploy, now: now.addingTimeInterval(1), seen: false))
        #expect(!DeployDots.isShown(deploy, now: now.addingTimeInterval(3), seen: false))
        deploy.error = "boom"
        #expect(DeployDots.isShown(deploy, now: now.addingTimeInterval(30), seen: false))
        #expect(!DeployDots.isShown(deploy, now: now.addingTimeInterval(30), seen: true))
        #expect(!DeployDots.isShown(deploy, now: now.addingTimeInterval(61), seen: false))
    }
}

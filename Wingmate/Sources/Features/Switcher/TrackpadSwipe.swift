import AppKit

/// The trackpad's raw touches (the private MultitouchSupport framework, looked up at run time):
/// a horizontal swipe with the chosen number of fingers opens the switcher, moving them steps
/// the choice, lifting them switches (spec AS-11). A swipe up with its own number of fingers
/// opens the module switcher the same way (spec QS-2).
final class TrackpadSwipe: @unchecked Sendable {
    /// One finger as the framework reports it (layout as used by open-source tools).
    private struct Touch {
        var frame: Int32
        var timestamp: Double
        var identifier: Int32
        var state: Int32
        var fingerID: Int32
        var handID: Int32
        var normalizedX: Float
        var normalizedY: Float
        var velocityX: Float
        var velocityY: Float
        var size: Float
        var zero1: Int32
        var angle: Float
        var majorAxis: Float
        var minorAxis: Float
        var absoluteX: Float
        var absoluteY: Float
        var absoluteVelocityX: Float
        var absoluteVelocityY: Float
        var zero2: Int32
        var zero3: Int32
        var density: Float
    }

    private typealias Callback = @convention(c) (Int32, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32
    private typealias CreateList = @convention(c) () -> Unmanaged<CFArray>?
    private typealias Register = @convention(c) (UnsafeMutableRawPointer, Callback) -> Void
    private typealias Start = @convention(c) (UnsafeMutableRawPointer, Int32) -> Void
    private typealias Stop = @convention(c) (UnsafeMutableRawPointer) -> Void
    private typealias Unregister = @convention(c) (UnsafeMutableRawPointer, Callback) -> Void

    /// Which gesture started: sideways for the window switcher, up for the module switcher.
    enum Mode: Sendable { case sideways, upward }

    enum Event: Sendable {
        /// A switcher's fingers just landed: a swipe may follow, so its list gets ready (spec AS-24, QS-21).
        case touched(Mode)
        /// `latency`: seconds since the fingers landed (for the log).
        case began(Mode, latency: Double)
        /// Horizontal travel since the start, in trackpad widths (−1…1).
        case moved(Double)
        case ended(cancelled: Bool)
        /// The system's Space-switching swipe started, and its fingers lifted (spec N-39).
        case spaceBegan
        case spaceLifted
        /// The system's Mission Control swipe went up or down; nil: its fingers lifted (spec N-71).
        case mission(isUp: Bool?)

        /// A switcher's own swipe begins.
        var startsSwipe: Bool {
            switch self {
            case .touched, .began: true
            default: false
            }
        }
    }

    /// Fingers that make the gesture; 0 turns it off. Read on the touch thread.
    nonisolated(unsafe) static var fingers = 3
    /// Fingers of the swipe up (spec QS-1); 0 turns it off.
    nonisolated(unsafe) static var upFingers = 0
    /// Fingers of the system's Space-switching swipe (spec N-39); 0: not watched.
    nonisolated(unsafe) static var spaceFingers = 0
    nonisolated(unsafe) private static var spaceStart: (x: Float, y: Float)?
    nonisolated(unsafe) private static var isSpaceSwiping = false
    /// Fingers of the system's Mission Control swipe (spec N-71); 0: not watched.
    nonisolated(unsafe) static var missionFingers = 0
    static var isWanted: Bool { fingers > 0 || upFingers > 0 || spaceFingers > 0 || missionFingers > 0 }
    nonisolated(unsafe) private static var missionStart: (x: Float, y: Float)?
    nonisolated(unsafe) private static var missionUp: Bool?
    nonisolated(unsafe) private static var handler: (@Sendable (Event) -> Void)?
    nonisolated(unsafe) private static var startX: Float?
    nonisolated(unsafe) private static var startY: Float = 0
    nonisolated(unsafe) private static var mode: Mode?
    /// Where a swipe up began, and the highest point since: moving down from it cancels (spec QS-8).
    nonisolated(unsafe) private static var upOriginX: Float = 0
    nonisolated(unsafe) private static var peakY: Float = 0
    nonisolated(unsafe) private static var lastCount = 0
    /// Cancelled by a vertical swipe: nothing more until the fingers lift.
    nonisolated(unsafe) private static var isSpent = false
    /// Most fingers down since the trackpad was last empty: a 4-finger swipe passes through 3.
    nonisolated(unsafe) private static var mostFingers = 0
    /// Frames with exactly the wanted fingers, so fingers still landing do not start it.
    nonisolated(unsafe) private static var steadyFrames = 0
    /// When the fingers became exactly the wanted number (the frame's time, seconds); −1: not yet.
    nonisolated(unsafe) private static var steadySince: Double = -1
    nonisolated(unsafe) private static var lastTimestamp: Double = 0
    /// The trackpads listened to, stopped and listened to afresh after a wake (spec AS-23).
    nonisolated(unsafe) private static var devices: [AnyObject] = []
    nonisolated(unsafe) private static var wakeObserver: NSObjectProtocol?
    nonisolated(unsafe) private static var lastX: Float = 0
    nonisolated(unsafe) private static var lastY: Float = 0
    nonisolated(unsafe) private static var started = false
    /// When the wanted fingers landed (the frame's time, seconds), for the log (spec AS-24).
    nonisolated(unsafe) private static var landedAt: Double = 0
    /// Held while the trackpad is listened to: no App Nap, so the first swipe after a long idle
    /// time is as quick as any other (spec AS-24).
    nonisolated(unsafe) private static var activity: NSObjectProtocol?

    /// Minimum horizontal travel before the switcher opens, so a resting hand does nothing (spec AS-21);
    /// short, so it starts at once (spec AS-28).
    private static let openDistance: Float = 0.045
    /// Vertical travel (up or down) that cancels an open switcher at once (spec AS-11c), only
    /// when it is clearly more than the horizontal one: a hand swiping sideways drifts too (spec AS-21).
    private static let cancelDistance: Float = 0.25
    private static let cancelDominance: Float = 1.5
    /// Touch states of a finger that is really on the trackpad: "make touch" (3) and "touching" (4);
    /// 5 is lifting, 1-2 and 6-7 hovering or lingering.
    /// Hovering, lifting and lingering contacts jump about and must not count (spec AS-21).
    private static let downStates: Set<Int32> = [3, 4]
    /// Frames (~8 ms each) the fingers must stay exactly the wanted number before it opens.
    private static let steadyNeeded = 6
    /// …or this long: an idle trackpad sends fewer frames at first, and a quick swipe was over
    /// before six of them came (spec AS-23).
    private static let steadyTime = 0.045

    /// Starts listening once; `handler` gets the events on the main queue.
    static func start(_ handler: @escaping @Sendable (Event) -> Void) {
        self.handler = handler
        // Only the switchers need the quick first swipe; the Space swipe alone keeps App Nap (spec N-39).
        if activity == nil, fingers > 0 || upFingers > 0 {
            activity = ProcessInfo.processInfo.beginActivity(
                options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical], reason: "Trackpad swipes switch windows at once"
            )
        }
        guard !started else { return }
        started = true
        listen()
        // After sleep the trackpads may come back as new devices: listen to them afresh (spec AS-23).
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { TrackpadSwipe.listen() }
        }
    }

    nonisolated(unsafe) private static let library = dlopen(
        "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_LAZY
    )

    /// Stops the trackpads listened to so far and listens to the current ones.
    private static func listen() {
        guard let library,
              let createPointer = dlsym(library, "MTDeviceCreateList"),
              let registerPointer = dlsym(library, "MTRegisterContactFrameCallback"),
              let startPointer = dlsym(library, "MTDeviceStart")
        else {
            DiagnosticsLog.append("spaces", "trackpad touches not available")
            return
        }
        if !devices.isEmpty, let stopPointer = dlsym(library, "MTDeviceStop"),
           let unregisterPointer = dlsym(library, "MTUnregisterContactFrameCallback") {
            let stop = unsafeBitCast(stopPointer, to: Stop.self)
            let unregister = unsafeBitCast(unregisterPointer, to: Unregister.self)
            for device in devices {
                let pointer = Unmanaged.passUnretained(device).toOpaque()
                unregister(pointer, frameCallback)
                stop(pointer)
            }
        } else if !devices.isEmpty {
            // Without a way to stop the old ones, listening twice would double every frame.
            return
        }
        let create = unsafeBitCast(createPointer, to: CreateList.self)
        let register = unsafeBitCast(registerPointer, to: Register.self)
        let begin = unsafeBitCast(startPointer, to: Start.self)
        guard let found = create()?.takeRetainedValue() as? [AnyObject] else { return }
        for device in found {
            let pointer = Unmanaged.passUnretained(device).toOpaque()
            register(pointer, frameCallback)
            begin(pointer, 0)
        }
        devices = found
    }

    private static let frameCallback: Callback = { _, data, count, timestamp, _ in
        TrackpadSwipe.frame(data: data, count: Int(count), timestamp: timestamp)
        return 0
    }

    private static func frame(data: UnsafeMutableRawPointer?, count: Int, timestamp: Double) {
        lastTimestamp = timestamp
        let sideways = fingers
        let upward = upFingers
        guard isWanted, let data else { return }
        let all = data.bindMemory(to: Touch.self, capacity: max(count, 1))
        let touches = (0..<count).map { all[$0] }.filter { downStates.contains($0.state) }
        let count = touches.count
        spaceFrame(touches)
        missionFrame(touches)
        guard sideways > 0 || upward > 0 else { return }
        let wanted = wantedFingers(count: count, sideways: sideways, upward: upward)
        // A finger more or less: the average jumps, so the gesture starts over from here.
        if count != lastCount, mode == nil {
            startX = nil
            steadyFrames = 0
            steadySince = -1
            if count > 0, count == sideways || count == upward, mostFingers <= count {
                // Ready the list now: the swipe itself then has nothing to wait for (spec AS-24, QS-21).
                landedAt = timestamp
                send(.touched(count == sideways ? .sideways : .upward))
            }
        }
        lastCount = count
        mostFingers = max(mostFingers, count)
        if count > wanted || mostFingers > wanted {
            // More fingers than the switcher's: a Space swipe or the like, not ours (spec AS-11d).
            if mode != nil { send(.ended(cancelled: true)) }
            mode = nil
            isSpent = true
            lifted(count: count, wanted: wanted)
        } else if count == wanted {
            steadyFrames += 1
            if steadySince < 0 { steadySince = timestamp }
            var sumX: Float = 0
            var sumY: Float = 0
            for touch in touches {
                sumX += touch.normalizedX
                sumY += touch.normalizedY
            }
            moved(x: sumX / Float(count), y: sumY / Float(count), count: count)
        } else {
            // Fingers lifted: switch.
            if mode != nil { send(.ended(cancelled: false)) }
            mode = nil
            lifted(count: count, wanted: wanted)
        }
    }

    /// The fingers the gesture under way needs, or the count down if a gesture takes that many.
    private static func wantedFingers(count: Int, sideways: Int, upward: Int) -> Int {
        switch mode {
        case .sideways: return sideways
        case .upward: return upward
        case nil: return count > 0 && (count == sideways || count == upward) ? count : max(sideways, upward)
        }
    }

    /// The fingers' average position, with exactly the wanted number down.
    private static func moved(x: Float, y: Float, count: Int) {
        lastX = x
        lastY = y
        guard let origin = startX else {
            startX = x
            startY = y
            return
        }
        let travel = x - origin
        let rise = y - startY
        switch mode {
        case .sideways:
            if abs(rise) >= cancelDistance, abs(rise) > abs(travel) * cancelDominance {
                // Swiped up or down: cancel now, without switching (spec AS-11c).
                cancel()
                return
            }
            send(.moved(Double(travel)))
        case .upward:
            peakY = max(peakY, y)
            if peakY - y >= cancelDistance {
                // Back down: cancel, no module opens (spec QS-8).
                cancel()
                return
            }
            send(.moved(Double(x - upOriginX)))
        case nil:
            guard !isSpent, isSteady else { return }
            if count == fingers, abs(travel) >= openDistance, abs(travel) > abs(rise) {
                mode = .sideways
                send(.began(.sideways, latency: lastTimestamp - landedAt))
                send(.moved(Double(travel)))
            } else if count == upFingers, rise >= openDistance, rise > abs(travel) {
                // A swipe up: the module switcher (spec QS-2); sideways steps count from here.
                mode = .upward
                upOriginX = x
                peakY = y
                send(.began(.upward, latency: 0))
            }
        }
    }

    /// Exactly the wanted fingers for six frames, or for `steadyTime` when frames come slowly.
    private static var isSteady: Bool {
        steadyFrames >= steadyNeeded || (steadyFrames >= 2 && steadySince >= 0 && lastTimestamp - steadySince >= steadyTime)
    }

    private static func cancel() {
        mode = nil
        isSpent = true
        send(.ended(cancelled: true))
    }

    private static func lifted(count: Int, wanted: Int) {
        startX = nil
        steadyFrames = 0
        steadySince = -1
        if count < wanted { reset() }
    }

    private static func reset() {
        isSpent = false
        mostFingers = 0
    }

    private static func send(_ event: Event) {
        guard let handler else { return }
        DispatchQueue.main.async { handler(event) }
    }
}

extension TrackpadSwipe {
    /// The Space swipe: its fingers moved sideways far enough, then lifted (spec N-39).
    private static func spaceFrame(_ touches: [Touch]) {
        let wanted = spaceFingers
        guard wanted > 0 else { return }
        guard touches.count == wanted else {
            if touches.count < wanted, isSpaceSwiping { send(.spaceLifted) }
            if touches.count < wanted || !isSpaceSwiping { isSpaceSwiping = false }
            spaceStart = nil
            return
        }
        let x = touches.reduce(0) { $0 + $1.normalizedX } / Float(wanted)
        let y = touches.reduce(0) { $0 + $1.normalizedY } / Float(wanted)
        guard let start = spaceStart else {
            spaceStart = (x, y)
            return
        }
        if !isSpaceSwiping, missionUp == nil, SpaceSwipe.isSideways(across: x - start.x, along: y - start.y, distance: openDistance) {
            isSpaceSwiping = true
            send(.spaceBegan)
        }
    }

    /// The Mission Control swipe, also pulled back the other way before the fingers lift (spec N-71).
    private static func missionFrame(_ touches: [Touch]) {
        let wanted = missionFingers
        guard wanted > 0 else { return }
        guard touches.count == wanted else {
            if touches.count < wanted, missionUp != nil {
                missionUp = nil
                send(.mission(isUp: nil))
            }
            missionStart = nil
            return
        }
        let x = touches.reduce(0) { $0 + $1.normalizedX } / Float(wanted)
        let y = touches.reduce(0) { $0 + $1.normalizedY } / Float(wanted)
        guard let start = missionStart else {
            missionStart = (x, y)
            return
        }
        let rise = y - start.y
        if missionUp == (rise > 0) {
            missionStart = (x, y)
        } else if !isSpaceSwiping, SpaceSwipe.isSideways(across: rise, along: x - start.x, distance: openDistance) {
            missionStart = (x, y)
            missionUp = rise > 0
            send(.mission(isUp: rise > 0))
        }
    }
}

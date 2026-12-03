import AppKit

/// Keeps the apps a swipe most likely switches to awake (spec AS-26). After a long idle time
/// macOS puts a covered app to sleep (App Nap) and the window server waits for it before its
/// window comes forward; one Accessibility question wakes it. The app used before the current one
/// is asked every `interval`, and the likely targets again as soon as the fingers land.
@MainActor
enum AppWaker {
    /// How often the previous app is woken while the switcher is on.
    static let interval: TimeInterval = 20

    /// The app that was in front before the current one.
    private(set) static var previous: pid_t?
    private static var current: pid_t?
    private static var observer: NSObjectProtocol?
    private static var timer: Timer?

    /// Starts following the front app and waking the previous one; `isOn` is asked each time.
    static func start(isOn: @escaping @MainActor () -> Bool) {
        guard observer == nil else { return }
        current = NSWorkspace.shared.frontmostApplication?.processIdentifier
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { note in
            let pid = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier
            MainActor.assumeIsolated { noteFront(pid) }
        }
        let timer = Timer(timeInterval: interval, repeats: true) { _ in
            MainActor.assumeIsolated {
                guard isOn(), let previous else { return }
                wake([previous])
            }
        }
        // A sleeping Mac is not woken for this.
        timer.tolerance = 5
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    static func noteFront(_ pid: pid_t?) {
        guard let pid, pid != current else { return }
        if let current, current != getpid() { previous = current }
        current = pid
    }

    /// Asks each app one cheap question off the main thread, which wakes it from App Nap.
    static func wake(_ pids: [pid_t]) {
        let own = getpid()
        for pid in Set(pids) where pid != own {
            DispatchQueue.global(qos: .userInteractive).async {
                let app = AXUIElementCreateApplication(pid)
                AXUIElementSetMessagingTimeout(app, 0.3)
                var value: CFTypeRef?
                AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &value)
            }
        }
    }
}

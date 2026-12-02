import AppKit
import ApplicationServices

/// Keeps the macOS call banner off screen while the notch shows the call (spec P-7). Notification
/// Center draws its banners in a screen-sized window whose position Accessibility may set: moved
/// far above the screens, the banner is not seen, but its buttons still answer (spec P-2).
@MainActor
final class CallBannerHider {
    nonisolated static let bundleID = "com.apple.notificationcenterui"
    /// Far above every display arrangement.
    nonisolated static let hiddenY: CGFloat = -30000
    /// A window this high up was put there by Wingmate.
    nonisolated private static let hiddenLimit: CGFloat = -10000

    /// Where the moved windows were, in the order they were moved.
    private var originals: [CGPoint] = []
    private var observer: AXObserver?
    private var observedPID: pid_t = 0
    /// Called when Notification Center adds a window or an element: a banner may have come.
    var onNewBanner: (pid_t) -> Void = { _ in }

    static func isNotificationCenter(_ pid: pid_t) -> Bool {
        NSRunningApplication(processIdentifier: pid)?.bundleIdentifier == bundleID
    }

    static var notificationCenterPID: pid_t? {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first?.processIdentifier
    }

    /// Moves Notification Center's windows off screen; windows already moved stay as they are.
    func hide(pid: pid_t) {
        let moved = Self.move(pid: pid)
        guard !moved.isEmpty else { return }
        originals += moved
        DiagnosticsLog.append("calls", "macOS call banner hidden (\(moved.count) window\(moved.count == 1 ? "" : "s"))")
    }

    /// Puts the moved windows back.
    func restore() {
        guard !originals.isEmpty, let pid = Self.notificationCenterPID else {
            originals = []
            return
        }
        let count = Self.putBack(pid: pid, to: originals)
        originals = []
        DiagnosticsLog.append("calls", "macOS banner window back (\(count))")
    }

    /// A window an earlier run left off screen (a crash during a call) comes back at launch.
    static func restoreLeftovers() {
        guard let pid = notificationCenterPID else { return }
        let count = putBack(pid: pid, to: [])
        if count > 0 { DiagnosticsLog.append("calls", "macOS banner window left off screen, put back") }
    }

    /// Watches Notification Center for new windows and elements, so a call banner is found as it
    /// comes, not at the next second's look (spec P-7).
    func observe() {
        guard let pid = Self.notificationCenterPID, observer == nil || observedPID != pid else { return }
        stopObserving()
        var created: AXObserver?
        let callback: AXObserverCallback = { _, _, _, refcon in
            guard let refcon else { return }
            let hider = Unmanaged<CallBannerHider>.fromOpaque(refcon).takeUnretainedValue()
            MainActor.assumeIsolated { hider.onNewBanner(hider.observedPID) }
        }
        guard AXObserverCreate(pid, callback, &created) == .success, let created else { return }
        let root = AXUIElementCreateApplication(pid)
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        for notification in [kAXWindowCreatedNotification, kAXCreatedNotification] {
            AXObserverAddNotification(created, root, notification as CFString, refcon)
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(created), .commonModes)
        observer = created
        observedPID = pid
    }

    func stopObserving() {
        if let observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        }
        observer = nil
        observedPID = 0
    }

    // MARK: - Accessibility

    private static func windows(of pid: pid_t) -> [AXUIElement] {
        let root = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(root, 0.25)
        return NativeBannerDismisser.children(of: root, attribute: kAXWindowsAttribute)
    }

    private static func position(of window: AXUIElement) -> CGPoint? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXValueGetTypeID()
        else { return nil }
        var point = CGPoint.zero
        // swiftlint:disable:next force_cast
        return AXValueGetValue(value as! AXValue, .cgPoint, &point) ? point : nil
    }

    @discardableResult
    private static func set(_ window: AXUIElement, to point: CGPoint) -> Bool {
        var point = point
        guard let value = AXValueCreate(.cgPoint, &point) else { return false }
        return AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, value) == .success
    }

    /// The positions of the windows moved now.
    private static func move(pid: pid_t) -> [CGPoint] {
        var moved: [CGPoint] = []
        for window in windows(of: pid) {
            guard let point = position(of: window), point.y > hiddenLimit else { continue }
            if set(window, to: CGPoint(x: point.x, y: hiddenY)) { moved.append(point) }
        }
        return moved
    }

    /// Moves the off-screen windows back, to their saved places in order, otherwise to the top of
    /// their column. Returns how many came back.
    private static func putBack(pid: pid_t, to saved: [CGPoint]) -> Int {
        var saved = saved
        var count = 0
        for window in windows(of: pid) {
            guard let point = position(of: window), point.y <= hiddenLimit else { continue }
            let target = saved.isEmpty ? CGPoint(x: point.x, y: 0) : saved.removeFirst()
            if set(window, to: target) { count += 1 }
        }
        return count
    }
}

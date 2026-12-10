import AppKit

/// Which Wingmate takes the shortcuts and trackpad swipes: the Dev build while the pointer is on one of
/// its windows, the Wingmate in the notch otherwise (spec U-22). The Dev build tells the other one.
enum DevPointer {
    private static let changed = Notification.Name("com.peterkereki.Wingmate.devPointer")

    /// Set and read on the main thread only, also from Carbon hotkey callbacks.
    nonisolated(unsafe) private(set) static var isOnDev = false

    /// This app should act on a shortcut or a trackpad swipe now.
    static var ownsInput: Bool { AppInfo.isDevWindow ? isOnDev : !isOnDev }

    @MainActor
    static func start() {
        guard !AppInfo.isRunningTests else { return }
        if AppInfo.isDevWindow { watchPointer() } else { listen() }
    }

    /// The Dev build: whether the window under the pointer is one of its own, ten times a second.
    @MainActor
    private static func watchPointer() {
        let timer = Timer(timeInterval: 0.1, repeats: true) { _ in
            MainActor.assumeIsolated {
                let number = NSWindow.windowNumber(at: NSEvent.mouseLocation, belowWindowWithWindowNumber: 0)
                let inside = NSApp.windows.contains { $0.windowNumber == number && $0.isVisible }
                guard inside != isOnDev else { return }
                isOnDev = inside
                DistributedNotificationCenter.default().postNotificationName(
                    changed, object: inside ? "1" : "0", userInfo: nil, deliverImmediately: true
                )
            }
        }
        RunLoop.main.add(timer, forMode: .common)
    }

    /// The Wingmate in the notch: follows the Dev build's word, and takes over when it quits.
    @MainActor
    private static func listen() {
        DistributedNotificationCenter.default().addObserver(forName: changed, object: nil, queue: .main) { note in
            let inside = note.object as? String == "1"
            MainActor.assumeIsolated { isOnDev = inside }
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main
        ) { note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            guard app?.bundleIdentifier?.hasSuffix(".debug") == true else { return }
            MainActor.assumeIsolated { isOnDev = false }
        }
    }
}

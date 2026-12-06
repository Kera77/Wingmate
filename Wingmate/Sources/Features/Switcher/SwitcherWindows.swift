import AppKit
import ApplicationServices

/// One entry of the switcher: a window, or an app when grouped (spec AS-2).
struct SwitcherItem: Identifiable, Equatable, Sendable {
    let windowID: CGWindowID
    let pid: pid_t
    let bundleID: String?
    let appName: String
    let title: String
    let bounds: CGRect
    var isMinimized = false

    var id: CGWindowID { windowID }
    /// The window title, or the app's name when the window has none.
    var label: String { title.isEmpty ? appName : title }
}

/// The windows the switcher lists, in front-to-back order, and switching to one (spec AS-2,
/// AS-3, AS-13).
@MainActor
enum SwitcherWindows {
    struct Options: Sendable {
        var scope = SwitcherScope.currentSpace
        var groupsByApp = false
        var showsMinimized = false
        var showsHidden = false
        /// Only windows on this display (global, top-left origin like the window list).
        var display: CGRect?
        var excluded: [String] = []
        /// Only windows mostly hidden behind others; minimized, hidden and other Spaces' count
        /// as hidden (spec AS-14).
        var onlyCovered = false
        /// The share of a window that must be covered.
        var coverThreshold = 0.5
        /// Only this app's windows cover (the focused one, spec AS-22); nil: any window.
        var coveringPID: pid_t?
    }

    struct AppInfo: Sendable {
        let name: String
        let bundleID: String?
        let isHidden: Bool
    }

    static func list(_ options: Options) -> [SwitcherItem] {
        let flags: CGWindowListOption = options.scope == .currentSpace
            ? [.optionOnScreenOnly, .excludeDesktopElements] : [.optionAll, .excludeDesktopElements]
        let info = CGWindowListCopyWindowInfo(flags, kCGNullWindowID) as? [[String: Any]] ?? []
        var apps: [pid_t: AppInfo] = [:]
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            apps[app.processIdentifier] = AppInfo(
                name: app.localizedName ?? "", bundleID: app.bundleIdentifier, isHidden: app.isHidden
            )
        }
        var minimized: Set<CGWindowID> = []
        if options.showsMinimized {
            for pid in apps.keys { minimized.formUnion(SkyLightFocus.minimizedWindowIDs(of: pid)) }
        }
        return items(from: info, apps: apps, minimized: minimized, ownPID: getpid(), options: options)
    }

    /// The pure choice: normal windows of regular apps, big enough, not excluded; the other
    /// Spaces' and minimized ones only when asked; grouped per app when asked.
    nonisolated static func items(
        from info: [[String: Any]], apps: [pid_t: AppInfo], minimized: Set<CGWindowID>, ownPID: pid_t, options: Options
    ) -> [SwitcherItem] {
        var result: [SwitcherItem] = []
        var seenApps: Set<pid_t> = []
        // Front to back: what lies above each window (spec AS-14).
        let covers = coveringRects(info, ownPID: ownPID, onlyPID: options.coveringPID)
        for (index, entry) in info.enumerated() {
            guard let id = entry[kCGWindowNumber as String] as? CGWindowID,
                  let pid = entry[kCGWindowOwnerPID as String] as? pid_t, pid != ownPID,
                  let app = apps[pid], !options.excluded.contains(app.bundleID ?? ""),
                  entry[kCGWindowLayer as String] as? Int ?? 0 == 0,
                  let boundsDictionary = entry[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDictionary as CFDictionary),
                  bounds.width >= 80, bounds.height >= 60
            else { continue }
            let isMinimized = minimized.contains(id)
            let onScreen = entry[kCGWindowIsOnscreen as String] as? Bool ?? true
            if app.isHidden, !options.showsHidden { continue }
            if isMinimized, !options.showsMinimized { continue }
            // Off screen and not minimized: another Space, only with "All apps".
            if !onScreen, !isMinimized, options.scope == .currentSpace { continue }
            if let display = options.display, !isMinimized, !display.intersects(bounds) { continue }
            if options.onlyCovered, onScreen, !isMinimized,
               coverage(of: bounds, by: covers.prefix(index).compactMap { $0 }) < options.coverThreshold {
                continue
            }
            if options.groupsByApp, !seenApps.insert(pid).inserted { continue }
            result.append(SwitcherItem(
                windowID: id, pid: pid, bundleID: app.bundleID, appName: app.name,
                title: entry[kCGWindowName as String] as? String ?? "", bounds: bounds, isMinimized: isMinimized
            ))
        }
        return result
    }

    /// For each entry, its frame if it is a visible normal window that can cover the ones below.
    /// With `onlyPID`, only that app's windows cover (spec AS-22).
    nonisolated static func coveringRects(_ info: [[String: Any]], ownPID: pid_t, onlyPID: pid_t? = nil) -> [CGRect?] {
        info.map { entry in
            let owner = entry[kCGWindowOwnerPID as String] as? pid_t
            guard entry[kCGWindowLayer as String] as? Int ?? 0 == 0,
                  entry[kCGWindowIsOnscreen as String] as? Bool ?? true,
                  owner != ownPID, onlyPID == nil || owner == onlyPID,
                  let boundsDictionary = entry[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDictionary as CFDictionary)
            else { return nil }
            return bounds
        }
    }

    /// The share of `rect` under the other rectangles, measured on a grid of points.
    nonisolated static func coverage(of rect: CGRect, by others: [CGRect]) -> Double {
        let overlapping = others.filter { $0.intersects(rect) }
        guard !overlapping.isEmpty, rect.width > 0, rect.height > 0 else { return 0 }
        let steps = 20
        var covered = 0
        for row in 0..<steps {
            for column in 0..<steps {
                let point = CGPoint(
                    x: rect.minX + (CGFloat(column) + 0.5) * rect.width / CGFloat(steps),
                    y: rect.minY + (CGFloat(row) + 0.5) * rect.height / CGFloat(steps)
                )
                if overlapping.contains(where: { $0.contains(point) }) { covered += 1 }
            }
        }
        return Double(covered) / Double(steps * steps)
    }

    /// Brings the window forward and its app to the front; a minimized window comes back first.
    /// The app comes forward at once through the window server, without waiting for it to answer
    /// (spec AS-25); the window is raised off the main thread, so an app that is slow to answer
    /// Accessibility (e.g. after a long idle time) holds nothing up (spec AS-23). If the private
    /// call is missing or refused, the app is activated the public way.
    static func activate(_ item: SwitcherItem) {
        guard let app = NSRunningApplication(processIdentifier: item.pid) else { return }
        let started = Date()
        if app.isHidden { app.unhide() }
        let pid = item.pid
        let windowID = item.windowID
        let unminimize = item.isMinimized
        let fast = !unminimize && SkyLightFocus.bringToFront(pid: pid, windowID: windowID)
        let frontMS = Int(Date().timeIntervalSince(started) * 1000)
        if !fast { app.activate() }
        noteActivation(of: pid, started: started, path: fast ? "skylight \(frontMS) ms" : "activate")
        DispatchQueue.global(qos: .userInteractive).async {
            let raiseStart = Date()
            raise(pid: pid, windowID: windowID, unminimize: unminimize)
            let raiseMS = Int(Date().timeIntervalSince(raiseStart) * 1000)
            DispatchQueue.main.async {
                if raiseMS > 150 { DiagnosticsLog.append("spaces", "switcher raise took \(raiseMS) ms") }
                // Once raised, the app again, so the raised window is its key one.
                if fast {
                    _ = SkyLightFocus.bringToFront(pid: pid, windowID: windowID)
                } else {
                    NSRunningApplication(processIdentifier: pid)?.activate()
                }
            }
        }
    }

    /// Logs how long the chosen app's window took to be the front one on screen, when it is slow,
    /// with the path it took (spec AS-24, AS-25, AS-26): that is what the eye sees, not only
    /// the app being marked active.
    private static func noteActivation(of pid: pid_t, started: Date, path: String) {
        activations += 1
        let token = activations
        func check(_ attempt: Int) {
            // A newer switch took over: this one is no longer wanted.
            guard token == activations else { return }
            if attempt == 6, frontWindowOwner() != pid {
                // Still not in front after 300 ms (a napping app ignored the window server):
                // the public way once more, so the switch never stays undone (spec AS-27).
                NSRunningApplication(processIdentifier: pid)?.activate()
                DiagnosticsLog.append("spaces", "switcher retry: activate after 300 ms (\(path))")
            }
            if frontWindowOwner() == pid {
                let elapsed = Int(Date().timeIntervalSince(started) * 1000)
                if elapsed > 150 { DiagnosticsLog.append("spaces", "switcher window in front after \(elapsed) ms (\(path))") }
            } else if attempt < 60 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { MainActor.assumeIsolated { check(attempt + 1) } }
            } else {
                DiagnosticsLog.append("spaces", "switcher window not in front after 3 s (\(path))")
            }
        }
        check(0)
    }

    /// Counts the switches, so only the latest one is checked and retried.
    private static var activations = 0

    /// The app of the topmost normal window on screen.
    private static func frontWindowOwner() -> pid_t? {
        let flags: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        let info = CGWindowListCopyWindowInfo(flags, kCGNullWindowID) as? [[String: Any]] ?? []
        let own = getpid()
        return info.lazy
            .filter { $0[kCGWindowLayer as String] as? Int ?? 0 == 0 && $0[kCGWindowOwnerPID as String] as? pid_t != own }
            .compactMap { $0[kCGWindowOwnerPID as String] as? pid_t }
            .first
    }

    nonisolated private static func raise(pid: pid_t, windowID: CGWindowID, unminimize: Bool) {
        guard let window = SkyLightFocus.axWindow(pid: pid, windowID: windowID) else { return }
        AXUIElementSetMessagingTimeout(window, 0.5)
        if unminimize { AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanFalse) }
        AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
        AXUIElementPerformAction(window, kAXRaiseAction as CFString)
    }

    /// The quick actions while the switcher is open (spec AS-10).
    static func close(_ item: SwitcherItem) {
        guard let window = SkyLightFocus.axWindow(pid: item.pid, windowID: item.windowID) else { return }
        var button: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, kAXCloseButtonAttribute as CFString, &button) == .success,
              let button, CFGetTypeID(button) == AXUIElementGetTypeID()
        else { return }
        AXUIElementPerformAction(unsafeBitCast(button, to: AXUIElement.self), kAXPressAction as CFString)
    }

    static func minimize(_ item: SwitcherItem) {
        guard let window = SkyLightFocus.axWindow(pid: item.pid, windowID: item.windowID) else { return }
        AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanTrue)
    }

    static func quit(_ item: SwitcherItem) {
        NSRunningApplication(processIdentifier: item.pid)?.terminate()
    }

    static func hide(_ item: SwitcherItem) {
        NSRunningApplication(processIdentifier: item.pid)?.hide()
    }
}

import AppKit
import ApplicationServices
import Carbon.HIToolbox
import SwiftUI

/// Moves windows into place with the Accessibility API: from shortcuts, or dragged to a screen
/// edge with a preview of where it lands (spec WS-1…WS-4).
@MainActor
final class WindowSnapper {
    static let shared = WindowSnapper()
    static let signature: OSType = 0x4459_4E57 // "DYNW"

    private let settings = WindowSnapSettings.shared
    private var references: [EventHotKeyRef] = []
    private var registered: [SnapAction: KeyShortcut] = [:]
    private var handler: EventHandlerRef?
    private var observer: ChangeObservation?
    private var monitor: Any?
    /// Each snapped window's frame before it was snapped, and where it was put (spec WS-4).
    private var before: [String: (original: CGRect, snapped: CGRect)] = [:]
    private var lastAction: LastAction?

    private struct LastAction {
        let action: SnapAction
        let window: String
        let step: Int
        let date: Date
    }
    private var drag: Drag?
    private lazy var preview = SnapPreview()

    private struct Drag {
        let window: AXUIElement
        let key: String
        let startFrame: CGRect
        var moving = false
        var target: SnapAction?
    }

    func start() {
        installHandler()
        observer = observeChanges { [settings] in
            _ = settings.isOn
            _ = settings.shortcuts
            _ = settings.snapsAtEdges
        } onChange: { [weak self] in
            self?.apply()
        }
        apply()
    }

    private func apply() {
        register(settings.isOn ? settings.shortcuts : [:])
        let watchesDrags = settings.isOn && settings.snapsAtEdges
        if watchesDrags, monitor == nil {
            monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]) { event in
                let type = event.type
                let point = NSEvent.mouseLocation
                MainActor.assumeIsolated { WindowSnapper.shared.mouse(type, at: point) }
            }
        } else if !watchesDrags, let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }

    // MARK: - Shortcuts

    private func register(_ wanted: [SnapAction: KeyShortcut]) {
        guard wanted != registered else { return }
        registered = wanted
        references.forEach { UnregisterEventHotKey($0) }
        references = []
        for (action, shortcut) in wanted {
            guard let index = SnapAction.allCases.firstIndex(of: action) else { continue }
            var reference: EventHotKeyRef?
            let id = EventHotKeyID(signature: Self.signature, id: UInt32(index + 1))
            let status = RegisterEventHotKey(shortcut.keyCode, shortcut.modifiers, id, GetApplicationEventTarget(), 0, &reference)
            if status == noErr, let reference {
                references.append(reference)
            } else {
                DiagnosticsLog.append("snap", "\(action.rawValue) \(shortcut.display) not registered (\(status))")
            }
        }
    }

    private func installHandler() {
        guard handler == nil else { return }
        let callback: EventHandlerUPP = { _, event, _ in
            guard let event else { return OSStatus(eventNotHandledErr) }
            var hotKey = EventHotKeyID()
            let status = GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                MemoryLayout<EventHotKeyID>.size, nil, &hotKey
            )
            guard status == noErr, hotKey.signature == WindowSnapper.signature else { return OSStatus(eventNotHandledErr) }
            let number = Int(hotKey.id)
            MainActor.assumeIsolated {
                let actions = SnapAction.allCases
                if actions.indices.contains(number - 1) { WindowSnapper.shared.perform(actions[number - 1]) }
            }
            return noErr
        }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), callback, 1, &spec, nil, &handler)
    }

    // MARK: - Snapping

    func perform(_ action: SnapAction) {
        guard let app = NSWorkspace.shared.frontmostApplication, !settings.excludedApps.contains(app.bundleIdentifier ?? ""),
              let window = Self.focusedWindow(of: app.processIdentifier), !Self.isFullScreen(window),
              let current = Self.frame(of: window) else { return }
        let key = Self.key(of: window, pid: app.processIdentifier)
        if action == .restore {
            if let saved = before[key] { Self.setFrame(saved.original, of: window) }
            before[key] = nil
            return
        }
        guard let screen = Self.screen(containing: current) else { return }
        var target: CGRect
        switch action {
        case .previousDisplay, .nextDisplay:
            let screens = NSScreen.screens
            guard screens.count > 1, let index = screens.firstIndex(of: screen) else { return }
            let next = screens[(index + (action == .nextDisplay ? 1 : screens.count - 1)) % screens.count]
            target = WindowSnapping.moved(current, from: Self.visible(screen), to: Self.visible(next))
        default:
            let step = stepFor(action, window: key, current: current)
            let resizable = Self.isResizable(window)
            target = WindowSnapping.frame(for: resizable ? action : .center, in: Self.visible(screen), current: current,
                                          gap: settings.gap, step: step)
        }
        if before[key] == nil || before[key]?.snapped != current { before[key] = (current, target) }
        before[key]?.snapped = target
        Self.setFrame(target, of: window)
        DiagnosticsLog.append("snap", action.rawValue)
    }

    /// Pressed again within two seconds on the same window: the next size (spec WS-2).
    private func stepFor(_ action: SnapAction, window: String, current: CGRect) -> Int {
        guard action.cycles, let last = lastAction, last.action == action, last.window == window,
              Date().timeIntervalSince(last.date) < 2, before[window]?.snapped == current else {
            lastAction = LastAction(action: action, window: window, step: 0, date: Date())
            return 0
        }
        let step = last.step + 1
        lastAction = LastAction(action: action, window: window, step: step, date: Date())
        return step
    }

    // MARK: - Dragging to an edge (spec WS-3, WS-4)

    private func mouse(_ type: NSEvent.EventType, at point: CGPoint) {
        switch type {
        case .leftMouseDown: mouseDown(at: point)
        case .leftMouseDragged: dragged(to: point)
        case .leftMouseUp: mouseUp(at: point)
        default: break
        }
    }

    private func mouseDown(at point: CGPoint) {
        drag = nil
        guard let window = Self.window(at: point), let frame = Self.frame(of: window) else { return }
        var pid: pid_t = 0
        AXUIElementGetPid(window, &pid)
        let bundle = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier ?? ""
        guard pid != ProcessInfo.processInfo.processIdentifier, !settings.excludedApps.contains(bundle) else { return }
        drag = Drag(window: window, key: Self.key(of: window, pid: pid), startFrame: frame)
    }

    private func dragged(to point: CGPoint) {
        guard var current = drag, let frame = Self.frame(of: current.window) else { return }
        if !current.moving {
            // Only a window being moved, not one being resized or a drag inside it.
            guard frame.origin != current.startFrame.origin, frame.size == current.startFrame.size else { return }
            current.moving = true
            restoreSize(current, pointer: point)
        }
        let primary = NSScreen.screens.first?.frame.height ?? 0
        let screen = NSScreen.screens.first { $0.frame.contains(point) }
        current.target = screen.flatMap { screen in
            WindowSnapping.edgeAction(at: WindowSnapping.flipped(CGRect(origin: point, size: .zero), primaryHeight: primary).origin,
                                      screen: WindowSnapping.flipped(screen.frame, primaryHeight: primary))
        }
        drag = current
        if let action = current.target, let screen {
            let target = WindowSnapping.frame(for: action, in: Self.visible(screen), current: frame, gap: settings.gap)
            preview.show(WindowSnapping.flipped(target, primaryHeight: primary))
        } else {
            preview.hide()
        }
    }

    private func mouseUp(at point: CGPoint) {
        preview.hide()
        defer { drag = nil }
        guard let current = drag, current.moving, let action = current.target,
              let frame = Self.frame(of: current.window), let screen = NSScreen.screens.first(where: { $0.frame.contains(point) })
        else { return }
        let target = WindowSnapping.frame(for: action, in: Self.visible(screen), current: frame, gap: settings.gap)
        before[current.key] = (before[current.key]?.original ?? current.startFrame, target)
        Self.setFrame(target, of: current.window)
        DiagnosticsLog.append("snap", "edge \(action.rawValue)")
    }

    /// A snapped window dragged away takes its earlier size, under the pointer (spec WS-4).
    private func restoreSize(_ drag: Drag, pointer: CGPoint) {
        guard let saved = before[drag.key], saved.snapped.size == drag.startFrame.size else { return }
        before[drag.key] = nil
        let primary = NSScreen.screens.first?.frame.height ?? 0
        let pointerTop = WindowSnapping.flipped(CGRect(origin: pointer, size: .zero), primaryHeight: primary).origin
        let share = (pointerTop.x - drag.startFrame.minX) / max(drag.startFrame.width, 1)
        let origin = CGPoint(x: pointerTop.x - saved.original.width * share, y: pointerTop.y - 10)
        Self.setFrame(CGRect(origin: origin, size: saved.original.size), of: drag.window)
    }

    // MARK: - Accessibility

    private static func visible(_ screen: NSScreen) -> CGRect {
        WindowSnapping.flipped(screen.visibleFrame, primaryHeight: NSScreen.screens.first?.frame.height ?? 0)
    }

    private static func screen(containing frame: CGRect) -> NSScreen? {
        let primary = NSScreen.screens.first?.frame.height ?? 0
        let center = CGPoint(x: frame.midX, y: primary - frame.midY)
        return NSScreen.screens.first { $0.frame.contains(center) } ?? NSScreen.main
    }

    private static func focusedWindow(of pid: pid_t) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid), kAXFocusedWindowAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement) // swiftlint:disable:this force_cast
    }

    private static func window(at point: CGPoint) -> AXUIElement? {
        let primary = NSScreen.screens.first?.frame.height ?? 0
        var element: AXUIElement?
        let system = AXUIElementCreateSystemWide()
        guard AXUIElementCopyElementAtPosition(system, Float(point.x), Float(primary - point.y), &element) == .success,
              let element else { return nil }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXWindowAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement) // swiftlint:disable:this force_cast
    }

    static func frame(of window: AXUIElement) -> CGRect? {
        var position: CFTypeRef?, size: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &position) == .success,
              AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &size) == .success,
              let position, let size else { return nil }
        var origin = CGPoint.zero, extent = CGSize.zero
        // swiftlint:disable force_cast
        AXValueGetValue(position as! AXValue, .cgPoint, &origin)
        AXValueGetValue(size as! AXValue, .cgSize, &extent)
        // swiftlint:enable force_cast
        return CGRect(origin: origin, size: extent)
    }

    private static func setFrame(_ frame: CGRect, of window: AXUIElement) {
        var origin = frame.origin, size = frame.size
        // Size, place, then size again: a window too big for its old place is held back by the screen edge.
        if let value = AXValueCreate(.cgSize, &size) { AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, value) }
        if let value = AXValueCreate(.cgPoint, &origin) { AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, value) }
        if let value = AXValueCreate(.cgSize, &size) { AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, value) }
    }

    private static func isFullScreen(_ window: AXUIElement) -> Bool {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(window, "AXFullScreen" as CFString, &value)
        return (value as? Bool) == true
    }

    private static func isResizable(_ window: AXUIElement) -> Bool {
        var settable: DarwinBoolean = false
        AXUIElementIsAttributeSettable(window, kAXSizeAttribute as CFString, &settable)
        return settable.boolValue
    }

    private static func key(of window: AXUIElement, pid: pid_t) -> String {
        "\(pid)-\(CFHash(window))"
    }
}

/// The see-through shape where a dragged window will land, in the notch's look (spec WS-3).
@MainActor
final class SnapPreview {
    private var panel: NSPanel?

    func show(_ frame: CGRect) {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        panel.setFrame(frame.insetBy(dx: 4, dy: 4), display: true)
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    func hide() {
        panel?.orderOut(nil)
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.ignoresMouseEvents = true
        panel.level = .floating
        panel.hasShadow = false
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
        panel.contentView = NSHostingView(rootView:
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.black.opacity(0.35))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.white.opacity(0.25), lineWidth: 1))
        )
        return panel
    }
}

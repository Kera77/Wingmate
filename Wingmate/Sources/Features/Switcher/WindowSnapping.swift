import AppKit
import Observation

/// Where a snapped window goes (spec WS-2).
enum SnapAction: String, CaseIterable, Identifiable, Codable, Sendable {
    case leftHalf, rightHalf, topHalf, bottomHalf
    case topLeft, topRight, bottomLeft, bottomRight
    case leftThird, centerThird, rightThird, leftTwoThirds, rightTwoThirds
    case maximize, center, restore, previousDisplay, nextDisplay

    var id: String { rawValue }

    var title: String {
        switch self {
        case .leftHalf: "Left Half"
        case .rightHalf: "Right Half"
        case .topHalf: "Top Half"
        case .bottomHalf: "Bottom Half"
        case .topLeft: "Top Left Quarter"
        case .topRight: "Top Right Quarter"
        case .bottomLeft: "Bottom Left Quarter"
        case .bottomRight: "Bottom Right Quarter"
        case .leftThird: "Left Third"
        case .centerThird: "Center Third"
        case .rightThird: "Right Third"
        case .leftTwoThirds: "Left Two Thirds"
        case .rightTwoThirds: "Right Two Thirds"
        case .maximize: "Fill the Screen"
        case .center: "Center"
        case .restore: "Restore"
        case .previousDisplay: "Previous Display"
        case .nextDisplay: "Next Display"
        }
    }

    /// The halves grow and shrink when pressed again: 1/2 → 2/3 → 1/3 (spec WS-2).
    var cycles: Bool { [.leftHalf, .rightHalf, .topHalf, .bottomHalf].contains(self) }
}

enum WindowSnapping {
    /// The window's frame for an action, all in screen coordinates with the origin top left.
    /// - Parameters:
    ///   - visible: the display's area without the menu bar and the Dock.
    ///   - step: how often a half was pressed in a row: 0 half, 1 two thirds, 2 one third.
    nonisolated static func frame(
        for action: SnapAction, in visible: CGRect, current: CGRect, gap: CGFloat = 0, step: Int = 0
    ) -> CGRect {
        let size = [0.5, 2.0 / 3, 1.0 / 3][step % 3]
        guard let unit = unitRect(for: action, size: size) else {
            let fitted = CGSize(width: min(current.width, visible.width), height: min(current.height, visible.height))
            return CGRect(x: visible.midX - fitted.width / 2, y: visible.midY - fitted.height / 2,
                          width: fitted.width, height: fitted.height).integral
        }
        let rect = CGRect(x: visible.minX + unit.minX * visible.width, y: visible.minY + unit.minY * visible.height,
                          width: unit.width * visible.width, height: unit.height * visible.height)
        return rect.insetBy(dx: gap / 2, dy: gap / 2).integral
    }

    /// The action's place as shares of the display; nil for those that keep the window's size.
    nonisolated static func unitRect(for action: SnapAction, size: CGFloat) -> CGRect? {
        switch action {
        case .leftHalf: CGRect(x: 0, y: 0, width: size, height: 1)
        case .rightHalf: CGRect(x: 1 - size, y: 0, width: size, height: 1)
        case .topHalf: CGRect(x: 0, y: 0, width: 1, height: size)
        case .bottomHalf: CGRect(x: 0, y: 1 - size, width: 1, height: size)
        default: fixedUnits[action]
        }
    }

    private nonisolated static let fixedUnits: [SnapAction: CGRect] = {
        let third = 1.0 / 3
        return [
            .topLeft: CGRect(x: 0, y: 0, width: 0.5, height: 0.5), .topRight: CGRect(x: 0.5, y: 0, width: 0.5, height: 0.5),
            .bottomLeft: CGRect(x: 0, y: 0.5, width: 0.5, height: 0.5), .bottomRight: CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5),
            .leftThird: CGRect(x: 0, y: 0, width: third, height: 1), .centerThird: CGRect(x: third, y: 0, width: third, height: 1),
            .rightThird: CGRect(x: 1 - third, y: 0, width: third, height: 1),
            .leftTwoThirds: CGRect(x: 0, y: 0, width: 2 * third, height: 1),
            .rightTwoThirds: CGRect(x: third, y: 0, width: 2 * third, height: 1), .maximize: CGRect(x: 0, y: 0, width: 1, height: 1)
        ]
    }()

    /// The same place on another display: the same share of its area (spec WS-2).
    nonisolated static func moved(_ frame: CGRect, from source: CGRect, to target: CGRect) -> CGRect {
        let scaleX = target.width / max(source.width, 1), scaleY = target.height / max(source.height, 1)
        return CGRect(
            x: target.minX + (frame.minX - source.minX) * scaleX, y: target.minY + (frame.minY - source.minY) * scaleY,
            width: frame.width * scaleX, height: frame.height * scaleY
        ).integral
    }

    /// The snap a drag to a screen edge asks for (spec WS-3); nil away from the edges. `point` and
    /// `screen` have their origin top left; the top edge right under the notch fills the screen.
    nonisolated static func edgeAction(at point: CGPoint, screen: CGRect, margin: CGFloat = 4, corner: CGFloat = 40) -> SnapAction? {
        let left = point.x <= screen.minX + margin, right = point.x >= screen.maxX - margin - 1
        let top = point.y <= screen.minY + margin, bottom = point.y >= screen.maxY - margin - 1
        let nearTop = point.y <= screen.minY + corner, nearBottom = point.y >= screen.maxY - corner
        if left { return nearTop ? .topLeft : nearBottom ? .bottomLeft : .leftHalf }
        if right { return nearTop ? .topRight : nearBottom ? .bottomRight : .rightHalf }
        if top { return .maximize }
        if bottom { return nil }
        return nil
    }

    /// Top-left-origin coordinates of an AppKit rectangle, and back (the same flip).
    nonisolated static func flipped(_ rect: CGRect, primaryHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }
}

/// Settings › Switcher › Window snapping (spec WS-1…WS-4).
@MainActor
@Observable
final class WindowSnapSettings {
    static let shared = WindowSnapSettings()

    var isOn: Bool { didSet { defaults.set(isOn, forKey: Key.isOn) } }
    var snapsAtEdges: Bool { didSet { defaults.set(snapsAtEdges, forKey: Key.edges) } }
    var gap: Double { didSet { defaults.set(gap, forKey: Key.gap) } }
    /// No shortcut is given by default (spec WS-2).
    var shortcuts: [SnapAction: KeyShortcut] {
        didSet { defaults.set(try? JSONEncoder().encode(shortcuts), forKey: Key.shortcuts) }
    }
    private(set) var excludedApps: [String] { didSet { defaults.set(excludedApps, forKey: Key.excluded) } }

    private enum Key {
        static let isOn = "snapIsOn", edges = "snapAtEdges", gap = "snapGap", shortcuts = "snapShortcuts"
        static let excluded = "snapExcludedApps"
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isOn = defaults.bool(forKey: Key.isOn)
        snapsAtEdges = defaults.object(forKey: Key.edges) as? Bool ?? true
        gap = min(max(defaults.double(forKey: Key.gap), 0), 20)
        shortcuts = defaults.data(forKey: Key.shortcuts)
            .flatMap { try? JSONDecoder().decode([SnapAction: KeyShortcut].self, from: $0) } ?? [:]
        excludedApps = defaults.stringArray(forKey: Key.excluded) ?? []
    }

    func setExcluded(_ identifier: String, _ excluded: Bool) {
        excludedApps.removeAll { $0 == identifier }
        if excluded { excludedApps.append(identifier) }
    }
}

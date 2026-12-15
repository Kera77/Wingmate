import AppKit
import SwiftUI

/// How the menu bar is coloured (spec MB-7, MB-8).
struct MenuBarTintStyle: Codable, Equatable, Sendable {
    enum Kind: String, Codable, CaseIterable, Sendable {
        case off = "Off"
        case solid = "Solid"
        case gradient = "Gradient"
    }

    /// Center: the middle colour between the start and the end (spec MB-15).
    enum Direction: String, Codable, CaseIterable, Sendable {
        case horizontal = "Left to right"
        case rightToLeft = "Right to left"
        case vertical = "Top to bottom"
        case bottomToTop = "Bottom to top"
        case center = "Center"

        var isVertical: Bool { self == .vertical || self == .bottomToTop }
        var isReversed: Bool { self == .rightToLeft || self == .bottomToTop }
    }

    /// Two colours, as hex ("#RRGGBB"); a solid tint uses the first.
    struct Pair: Codable, Equatable, Sendable {
        var start: String
        var end: String
        /// Optional third colour between the two (spec MB-7b); missing in older settings.
        var middle: String?
    }

    var kind: Kind = .off
    var direction: Direction = .horizontal
    var light = Pair(start: "#7F5AF0", end: "#2CB1BC")
    var dark = Pair(start: "#3A1C71", end: "#1B6CA8")
    var sameInBoth = true
    /// 0.1…1; over the menu bar at most 0.8, so its titles and icons show through (spec MB-9, MB-19).
    var opacity: Double = 0.5
    /// Where the middle colour stands in Center, 0.1…0.9 (spec MB-17); missing in older settings.
    var middleStop: Double?
    /// Up to where the start colour stays solid, and from where the end colour does (spec MB-18);
    /// missing in older settings: the very edges.
    var startStop: Double?
    var endStop: Double?
    /// The old Middle color switch (spec MB-7b): only read, a saved "on" loads as Center (spec MB-15).
    var usesMiddle: Bool?
    /// Center: the middle colour as wide as the notch, the outer colours rising from its edges
    /// (spec MB-24); missing in older settings: off.
    var followsNotch: Bool?
    /// Liquid glass takes the menu bar's colour (spec MB-25, MB-26); missing in older settings: off.
    var tintsNotchGlass: Bool?

    /// Center gradient following the notch (spec MB-24).
    var isFollowingNotch: Bool { kind == .gradient && direction == .center && followsNotch == true }

    /// Following the notch: the middle colour in the middle of the notch's `band` (0…1 of the strip), halfway
    /// to the outer ones at its edges; those are full where the plain Center gradient has them (spec MB-29).
    func notchStops(dark isDark: Bool, band: ClosedRange<Double>) -> [Gradient.Stop] {
        let hexes = colors(dark: isDark)
        guard hexes.count == 3 else { return stops(dark: isDark) }
        let colors = hexes.map(TintColor.color)
        return [
            .init(color: colors[0], location: 0), .init(color: colors[0], location: min(startLocation, band.lowerBound)),
            .init(color: TintColor.color(TintColor.halfway(hexes[0], hexes[1])), location: band.lowerBound),
            .init(color: colors[1], location: (band.lowerBound + band.upperBound) / 2),
            .init(color: TintColor.color(TintColor.halfway(hexes[1], hexes[2])), location: band.upperBound),
            .init(color: colors[2], location: max(endLocation, band.upperBound)), .init(color: colors[2], location: 1)
        ]
    }

    /// The colour Liquid glass takes: the menu bar's colours mixed, its blacks left out; nil when the
    /// menu bar is not coloured, all black, or the switch is off (spec MB-25, MB-26).
    func glassColor(dark isDark: Bool) -> NSColor? {
        guard kind != .off, tintsNotchGlass == true else { return nil }
        let rgbs = colors(dark: isDark).compactMap(TintColor.rgb).filter { max($0.red, $0.green, $0.blue) >= 0.1 }
        guard !rgbs.isEmpty else { return nil }
        let count = Double(rgbs.count)
        return NSColor(
            srgbRed: rgbs.map(\.red).reduce(0, +) / count, green: rgbs.map(\.green).reduce(0, +) / count,
            blue: rgbs.map(\.blue).reduce(0, +) / count, alpha: 1
        )
    }

    static let defaultMiddle = "#FFFFFF"

    static let opacityRange = 0.1...1.0
    /// Lying over the menu bar the tint lets its titles and icons through (spec MB-9).
    static let overMenuBarLimit = 0.8

    /// The menu bar's own background (System Settings › Menu Bar › Show menu bar background) hides
    /// anything behind it; without it the tint lies under the titles and may be solid (spec MB-19).
    /// macOS 26 and later leave the key out while the background is off (their default); before 26
    /// the menu bar always had one (spec MB-21).
    static var menuBarHasBackground: Bool {
        UserDefaults.standard.object(forKey: "SLSMenuBarUseBlurredAppearance") as? Bool
            ?? !ProcessInfo.processInfo.isOperatingSystemAtLeast(OperatingSystemVersion(majorVersion: 26, minorVersion: 0, patchVersion: 0))
    }

    /// The opacity the tint is drawn with (spec MB-7, MB-19).
    func shownOpacity(over: Bool) -> Double {
        min(max(opacity, Self.opacityRange.lowerBound), over ? Self.overMenuBarLimit : Self.opacityRange.upperBound)
    }
    static let middleStopRange = 0.1...0.9
    /// The marks the knobs snap to, and how near they have to come (spec MB-17).
    static let middleMarks: [Double] = [1.0 / 3, 0.5, 2.0 / 3]
    static let snapDistance = 0.03
    /// The knobs keep at least this far apart (spec MB-18).
    static let stopGap = 0.05

    /// The three knobs of the Color stops slider (spec MB-18).
    enum Stop: CaseIterable, Sendable {
        case start, middle, end
    }

    var middleLocation: Double {
        min(max(middleStop ?? 0.5, Self.middleStopRange.lowerBound), Self.middleStopRange.upperBound)
    }

    var startLocation: Double { min(max(startStop ?? 0, 0), middleLocation - Self.stopGap) }
    var endLocation: Double { max(min(endStop ?? 1, 1), middleLocation + Self.stopGap) }

    func location(of stop: Stop) -> Double {
        switch stop {
        case .start: startLocation
        case .middle: middleLocation
        case .end: endLocation
        }
    }

    /// Where a knob may go: between its neighbours, keeping the gap (spec MB-18).
    func range(of stop: Stop) -> ClosedRange<Double> {
        switch stop {
        case .start: 0...(middleLocation - Self.stopGap)
        case .end: (middleLocation + Self.stopGap)...1
        case .middle:
            max(Self.middleStopRange.lowerBound, startLocation + Self.stopGap)
                ... min(Self.middleStopRange.upperBound, endLocation - Self.stopGap)
        }
    }

    /// Puts a knob at `value`, snapped to a mark nearby and kept inside its range (spec MB-18).
    mutating func move(_ stop: Stop, to value: Double) {
        let placed = Self.snapped(value, in: range(of: stop))
        switch stop {
        case .start: startStop = placed
        case .middle: middleStop = placed
        case .end: endStop = placed
        }
    }

    /// A value near a mark lands on it; elsewhere it stays, inside the range (spec MB-17).
    static func snapped(_ value: Double, in range: ClosedRange<Double> = middleStopRange) -> Double {
        let clamped = min(max(value, range.lowerBound), range.upperBound)
        return middleMarks.first { range.contains($0) && abs($0 - clamped) <= snapDistance } ?? clamped
    }

    /// The gradient's stops: in Center the start colour solid up to its knob, the middle colour
    /// at its place, the end colour solid from its knob; else evenly (spec MB-17, MB-18).
    func stops(dark isDark: Bool) -> [Gradient.Stop] {
        let colors = colors(dark: isDark).map(TintColor.color)
        guard colors.count == 3 else {
            return colors.enumerated().map { .init(color: $1, location: Double($0) / Double(max(colors.count - 1, 1))) }
        }
        var stops: [Gradient.Stop] = [.init(color: colors[0], location: 0)]
        if startLocation > 0 { stops.append(.init(color: colors[0], location: startLocation)) }
        stops.append(.init(color: colors[1], location: middleLocation))
        if endLocation < 1 { stops.append(.init(color: colors[2], location: endLocation)) }
        stops.append(.init(color: colors[2], location: 1))
        return stops
    }

    func pair(dark isDark: Bool) -> Pair { isDark && !sameInBoth ? dark : light }

    /// The colours drawn, left to right or top to bottom (spec MB-7, MB-15).
    func colors(dark isDark: Bool) -> [String] {
        let pair = pair(dark: isDark)
        switch kind {
        case .off, .solid: return [pair.start, pair.start]
        case .gradient:
            if direction == .center { return [pair.start, pair.middle ?? Self.defaultMiddle, pair.end] }
            return direction.isReversed ? [pair.end, pair.start] : [pair.start, pair.end]
        }
    }

    /// Settings saved with Middle color on draw through the middle as before (spec MB-15).
    func migrated() -> Self {
        guard usesMiddle == true else { return self }
        var style = self
        style.usesMiddle = nil
        style.direction = .center
        return style
    }

    /// Ready-made gradients for the settings.
    static let presets: [(name: String, pair: Pair)] = [
        ("Dusk", Pair(start: "#7F5AF0", end: "#2CB1BC")),
        ("Sunset", Pair(start: "#FF6A3D", end: "#C33764")),
        ("Ocean", Pair(start: "#1B6CA8", end: "#20BF9F")),
        ("Forest", Pair(start: "#134E5E", end: "#71B280")),
        ("Graphite", Pair(start: "#232526", end: "#414345"))
    ]
}

/// Tints the menu bar on every display (spec MB-9, MB-10). With the menu bar's own background
/// on (the default), nothing behind the menu bar shows, so the tint lies over it, see-through,
/// so its titles and icons show and clicks go through; the notch's place stays black.
@MainActor
@Observable
final class MenuBarTintService {
    static let shared = MenuBarTintService()
    private static let key = "menuBarTint"

    var style: MenuBarTintStyle {
        didSet {
            if let data = try? JSONEncoder().encode(style) { defaults.set(data, forKey: Self.key) }
            update()
        }
    }

    private let defaults: UserDefaults
    @ObservationIgnored private var windows: [NSWindow] = []
    /// Where each window lies; built again only when this changes, so a Space switch does not flash (spec N-69).
    @ObservationIgnored private var strips: [Strip] = []

    private struct Strip: Equatable {
        /// `screen`: the display's frame, to hide the strip under a full-screen app there (spec MB-23).
        let frame, screen: CGRect
        let gap: ClosedRange<CGFloat>?
        let liesOver: Bool
    }
    @ObservationIgnored private var underFullScreen: [Bool] = []
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var isHiddenForMissionControl = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        style = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(MenuBarTintStyle.self, from: $0) }
            .map { $0.migrated() } ?? MenuBarTintStyle()
    }

    func start() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { MenuBarTintService.shared.update() }
        })
        // The menu bar's height changes when it is set to hide by itself.
        observers.append(DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("AppleInterfaceMenuBarHidingChangedNotification"), object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { MenuBarTintService.shared.update() }
        })
        // Every Space has its own wallpaper: its menu bar strip follows on the first visit (spec MB-20).
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { MenuBarTintService.shared.update() }
        })
        let isOn: @MainActor () -> Bool = { MenuBarTintService.shared.style.kind != .off }
        WindowListMonitor.shared.subscribe(every: 1, isActive: isOn) { MenuBarTintService.shared.checkFullScreen($0) }
        update()
    }

    /// A full-screen app hides the strip on its display; `.canJoinAllSpaces` alone kept it there (spec MB-23).
    private func checkFullScreen(_ listed: [ListedWindow]) {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        let covered = strips.map {
            FullScreenDetector.hasFullScreenWindow(in: listed, screenFrame: $0.screen, primaryHeight: primaryHeight)
        }
        guard covered != underFullScreen else { return }
        underFullScreen = covered
        applyAlpha()
    }

    private func applyAlpha() {
        for (index, window) in windows.enumerated() {
            let covered = underFullScreen.indices.contains(index) && underFullScreen[index]
            window.alphaValue = isHiddenForMissionControl || covered ? 0 : 1
        }
    }

    /// On quit the original wallpaper comes back (spec MB-20).
    func stop() {
        MenuBarWallpaper.apply(false, bars: [])
    }

    /// Mission Control: the strip goes with the notch (spec MB-10).
    func setHiddenForMissionControl(_ hidden: Bool) {
        isHiddenForMissionControl = hidden
        applyAlpha()
    }

    /// The menu bar's frame on a display, nil when it hides by itself. `drawn` is the height of
    /// the menu bar's own window, when the window server lists it (a point less than the room
    /// left above the visible frame on displays with a notch).
    nonisolated static func menuBarFrame(screen: CGRect, visible: CGRect, drawn: CGFloat? = nil) -> CGRect? {
        let room = screen.maxY - visible.maxY
        guard room > 10, room < 80 else { return nil }
        let height = drawn.map { min($0, room) } ?? room
        return CGRect(x: screen.minX, y: screen.maxY - height, width: screen.width, height: height)
    }

    /// Heights of the menu bar windows by their left edge.
    nonisolated private static func drawnMenuBars() -> [CGFloat: CGFloat] {
        let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        var heights: [CGFloat: CGFloat] = [:]
        for window in info where (window[kCGWindowName as String] as? String) == "Menubar" {
            guard let bounds = window[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: bounds as CFDictionary)
            else { continue }
            heights[rect.minX] = rect.height
        }
        return heights
    }

    /// The notch's place, left to right in the strip's own coordinates (spec MB-9: it stays black).
    nonisolated static func notchGap(screenWidth: CGFloat, left: CGRect?, right: CGRect?, screenMinX: CGFloat) -> ClosedRange<CGFloat>? {
        guard let left, let right, right.minX > left.maxX else { return nil }
        let start = left.maxX - screenMinX
        let end = right.minX - screenMinX
        guard start >= 0, end <= screenWidth else { return nil }
        return start...end
    }

    /// The tint lies over the menu bar (true) or under its titles (spec MB-9, MB-19).
    private(set) var liesOver = true
    /// The notch's width, for displays without one and the preview (spec MB-24).
    private(set) var notchWidth: CGFloat = 200
    /// Each display's closed or open notch as it is drawn now, in the strip's coordinates, by the
    /// display's frame (spec MB-28).
    private var notchBands: [String: ClosedRange<CGFloat>] = [:]

    /// The notch grew or shrank on a display; nil: no notch there any more (spec MB-28).
    func setNotchBand(_ band: ClosedRange<CGFloat>?, screen: CGRect) {
        let key = NSStringFromRect(screen)
        if notchBands[key] != band { notchBands[key] = band }
    }

    func notchBand(screen: CGRect?) -> ClosedRange<CGFloat>? {
        screen.flatMap { notchBands[NSStringFromRect($0)] }
    }

    // shortcut: the Show menu bar background setting is read on each update (settings shown,
    // displays changed), not watched; turned off meanwhile, the tint moves under on the next one.
    func update() {
        let over = MenuBarTintStyle.menuBarHasBackground
        if liesOver != over { liesOver = over }
        let drawn = Self.drawnMenuBars()
        var bars: [(NSScreen, CGFloat)] = []
        var wanted: [Strip] = []
        defer {
            show(wanted)
            MenuBarWallpaper.apply(style.kind != .off && !liesOver, bars: bars)
        }
        guard style.kind != .off else { return }
        if let notched = NSScreen.screens.first(where: { $0.auxiliaryTopLeftArea != nil }),
           let left = notched.auxiliaryTopLeftArea, let right = notched.auxiliaryTopRightArea, right.minX > left.maxX {
            notchWidth = right.minX - left.maxX
        }
        for screen in NSScreen.screens {
            guard let frame = Self.menuBarFrame(screen: screen.frame, visible: screen.visibleFrame, drawn: drawn[screen.frame.minX])
            else { continue }
            bars.append((screen, frame.height))
            let gap = Self.notchGap(
                screenWidth: frame.width, left: screen.auxiliaryTopLeftArea, right: screen.auxiliaryTopRightArea,
                screenMinX: screen.frame.minX
            )
            wanted.append(Strip(frame: frame, screen: screen.frame, gap: gap, liesOver: over))
        }
    }

    private func show(_ wanted: [Strip]) {
        if wanted != strips {
            windows.forEach { $0.orderOut(nil) }
            strips = wanted
            windows = wanted.map(makeWindow)
        }
        applyAlpha()
    }

    private func makeWindow(_ strip: Strip) -> NSWindow {
        let window = MenuBarTintPanel(
            contentRect: strip.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        // Over the menu bar (its own background hides anything behind it), under its menus and
        // under the notch's panel; without that background under its titles, over the windows (spec MB-19).
        window.level = liesOver ? .statusBar : NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue - 1)
        // Every Space, but not a full-screen app's (spec MB-10).
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: MenuBarTintView(service: self, gap: strip.gap, screen: strip.screen))
        window.sharingType = .readOnly
        window.setFrame(strip.frame, display: true)
        window.orderFrontRegardless()
        return window
    }
}

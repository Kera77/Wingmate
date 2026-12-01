import Foundation
import Observation

/// The tiles on the Home, where they sit, their own settings and the way back (spec HT-29, HT-38, HT-40).
@MainActor
@Observable
final class HomeTileSettings {
    static let shared = HomeTileSettings()

    /// How a module opened from a tile goes back to the Home (spec HT-40).
    enum BackGesture: String, CaseIterable, Identifiable, Sendable {
        case pinch
        case swipeDown

        var id: String { rawValue }

        var title: String {
            switch self {
            case .pinch: "Pinch"
            case .swipeDown: "Swipe down"
            }
        }
    }

    private enum Key {
        /// Before v1.7.2: the tiles in order (spec HT-23); read once into `layout`.
        static let tiles = "home.tiles"
        static let layout = "home.layout"
        static let backGesture = "home.backGesture"
        static let worldClockZone = "home.worldClockZone"
        static let runCommand = "home.runCommand"
        static let runName = "home.runName"
        static let traySource = "home.traySource"
    }

    /// Each tile and its place (spec HT-38).
    private(set) var slots: [HomeSlot] { didSet { defaults.set(slots.map(\.saved), forKey: Key.layout) } }
    var backGesture: BackGesture { didSet { defaults.set(backGesture.rawValue, forKey: Key.backGesture) } }

    /// The tiles in reading order.
    var tiles: [HomeTile] { HomeLayout.ordered(slots).map(\.tile) }

    /// The World clock tile's time zone, an IANA name (spec HT-29).
    var worldClockZone: String { didSet { defaults.set(worldClockZone, forKey: Key.worldClockZone) } }
    /// The Run tile's command and the name it shows (spec HT-29).
    var runCommand: String { didSet { defaults.set(runCommand, forKey: Key.runCommand) } }
    var runName: String { didSet { defaults.set(runName, forKey: Key.runName) } }
    /// Which folder the Files tile shows: the tray, Downloads, Screenshots or an attached folder (spec HT-77).
    var traySource: TrayTileSource { didSet { defaults.set(traySource.saved, forKey: Key.traySource) } }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        slots = Self.load(defaults)
        backGesture = defaults.string(forKey: Key.backGesture).flatMap(BackGesture.init(rawValue:)) ?? .pinch
        worldClockZone = defaults.string(forKey: Key.worldClockZone) ?? "America/New_York"
        runCommand = defaults.string(forKey: Key.runCommand) ?? ""
        runName = defaults.string(forKey: Key.runName) ?? ""
        traySource = defaults.string(forKey: Key.traySource).map(TrayTileSource.init(saved:)) ?? .tray
    }

    private static func load(_ defaults: UserDefaults) -> [HomeSlot] {
        if let saved = defaults.stringArray(forKey: Key.layout) {
            var slots: [HomeSlot] = []
            // Two size variants of one tile saved before: the first in reading order stays (spec HT-59).
            let read = HomeLayout.ordered(saved.compactMap(HomeSlot.init(saved:)))
            for slot in read where !slots.contains(where: { $0.tile == slot.tile }) {
                slots = HomeLayout.put(slot.tile, row: slot.row, column: slot.column, size: slot.size, in: slots)
            }
            if read.count > slots.count { DiagnosticsLog.append("home", "dropped \(read.count - slots.count) repeated tile sizes") }
            return slots
        }
        if let old = defaults.stringArray(forKey: Key.tiles) {
            let pairs = old.compactMap { HomeTile.legacy[$0] }.map { ($0.tile, $0.size) }
            let sizes = Dictionary(pairs, uniquingKeysWith: { first, _ in first })
            return HomeLayout.slots(from: HomeTile.decode(old), sizes: sizes)
        }
        return HomeLayout.slots(from: HomeTile.defaults, sizes: HomeTile.defaultSizes)
    }

    func contains(_ tile: HomeTile) -> Bool { slots.contains { $0.tile == tile } }

    /// A tile has a text field: the Home takes the keyboard (spec HT-28).
    var hasFields: Bool { tiles.contains { HomeTile.withFields.contains($0) } }

    /// The World clock's zone, or the Mac's own when the saved name is unknown.
    var worldClockTimeZone: TimeZone { TimeZone(identifier: worldClockZone) ?? .current }

    /// Puts a tile at a place, or moves it there; tiles it covers move on (spec HT-38).
    func put(_ tile: HomeTile, row: Int, column: Int, size: TileSize? = nil) {
        let next = HomeLayout.put(tile, row: row, column: column, size: size, in: slots)
        if Set(next) != Set(slots) { slots = next }
    }

    /// The + button and a double click: the first free place (spec HT-38), at a chosen size (spec HT-62).
    func add(_ tile: HomeTile, size: TileSize? = nil) {
        guard !contains(tile) else { return }
        let chosen = HomeSlot(tile: tile, row: 0, column: 0, size: size).size
        let spot = HomeLayout.firstFree(chosen, in: slots)
        slots.append(HomeSlot(tile: tile, row: spot.row, column: spot.column, size: chosen))
        DiagnosticsLog.append("home", "added tile \(tile.rawValue) \(chosen.label)")
    }

    /// The tile's size on the Home, nil when it is not there.
    func size(of tile: HomeTile) -> TileSize? { slots.first { $0.tile == tile }?.size }

    /// A new size where the tile stands; the tiles it now covers move on (spec HT-65).
    func resize(_ tile: HomeTile, to size: TileSize) {
        guard let slot = slots.first(where: { $0.tile == tile }), slot.size != size, tile.sizes.contains(size) else { return }
        put(tile, row: slot.row, column: slot.column, size: size)
        DiagnosticsLog.append("home", "resized tile \(tile.rawValue) to \(size.label)")
    }

    func remove(_ tile: HomeTile) {
        guard contains(tile) else { return }
        slots.removeAll { $0.tile == tile }
        DiagnosticsLog.append("home", "removed tile \(tile.rawValue)")
    }

    /// The default tiles (spec HT-17, HT-71).
    func reset() {
        slots = HomeLayout.slots(from: HomeTile.defaults, sizes: HomeTile.defaultSizes)
    }
}

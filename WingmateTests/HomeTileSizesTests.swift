import CoreGraphics
import Foundation
import SwiftUI
import Testing
@testable import Wingmate

@MainActor
struct HomeTileSizesTests {
    private func makeDefaults() -> UserDefaults {
        let name = "WingmateTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name) ?? .standard
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    private func makeModel() -> NotchViewModel {
        let geometry = NotchGeometry.make(
            screenFrame: CGRect(x: 0, y: 0, width: 1512, height: 982), safeAreaTop: 32,
            auxiliaryLeftWidth: 663.5, auxiliaryRightWidth: 663.5, menuBarHeight: 32
        )
        return NotchViewModel(settings: AppSettings(defaults: makeDefaults()), geometry: geometry, screenName: "Test")
    }

    // MARK: - One tile, several sizes (spec HT-58…HT-72)

    @Test func oldSizeVariantsBecomeOneTileWithItsSize() {
        #expect(HomeSlot(saved: "music.nowPlayingLarge@1,0") == HomeSlot(tile: .nowPlaying, row: 1, column: 0, size: .large))
        #expect(HomeSlot(saved: "calendar.calendarTall@0,0")?.size == .tallLarge)
        #expect(HomeSlot(saved: "music.nowPlaying@0,2:1x2")?.size == .wide)
        // A size the tile cannot take falls back to its default.
        #expect(HomeSlot(saved: "stats.cpu@0,0:3x5")?.size == .small)
        let slot = HomeSlot(tile: .nowPlaying, row: 2, column: 1, size: .large)
        #expect(HomeSlot(saved: slot.saved) == slot)
    }

    @Test func twoVariantsOfOneTileKeepTheFirst() {
        let defaults = makeDefaults()
        defaults.set(["home.clock@0,0", "home.clockWide@1,0", "stats.cpu@0,1"], forKey: "home.layout")
        let settings = HomeTileSettings(defaults: defaults)
        #expect(settings.slots.count(where: { $0.tile == .clock }) == 1)
        #expect(settings.size(of: .clock) == .small)
        #expect(settings.contains(.cpu))
    }

    @Test func resizingKeepsThePlaceAndPushesNeighbours() {
        let defaults = makeDefaults()
        let settings = HomeTileSettings(defaults: defaults)
        for tile in settings.tiles { settings.remove(tile) }
        settings.put(.weatherNow, row: 0, column: 0)
        settings.put(.cpu, row: 0, column: 1)
        settings.resize(.weatherNow, to: .large)
        #expect(settings.slots.first { $0.tile == .weatherNow } == HomeSlot(tile: .weatherNow, row: 0, column: 0, size: .large))
        #expect(settings.slots.first { $0.tile == .cpu }?.column == 2)
        // A size it cannot take is ignored.
        settings.resize(.cpu, to: .full)
        #expect(settings.size(of: .cpu) == .small)
        #expect(HomeTileSettings(defaults: defaults).size(of: .weatherNow) == .large)
    }

    @Test func theCornerSnapsToTheNearestAllowedSize() {
        #expect(HomeTile.nowPlaying.nearestSize(rows: 1.2, columns: 2.3) == .wide)
        #expect(HomeTile.nowPlaying.nearestSize(rows: 2.4, columns: 1.6) == .large)
        #expect(HomeTile.cpu.nearestSize(rows: 3, columns: 3) == .wide)
        #expect(HomeTile.version.nearestSize(rows: 3, columns: 3) == .small)
    }

    @Test func theDrawerFindsTilesByNameModuleAndKeyword() {
        #expect(HomeTile.cpu.matches("cpu"))
        #expect(HomeTile.rain.matches("eső"))
        #expect(HomeTile.aiApps.matches("chatgpt week"))
        #expect(HomeTile.planner.matches("calendar"))
        #expect(!HomeTile.cpu.matches("rain"))
        #expect(HomeTile.cpu.matches(""))
    }

    @Test func theTrayTileSourceIsSaved() {
        let defaults = makeDefaults()
        let settings = HomeTileSettings(defaults: defaults)
        #expect(settings.traySource == .tray)
        let folder = UUID()
        settings.traySource = .folder(folder)
        #expect(HomeTileSettings(defaults: defaults).traySource == .folder(folder))
        #expect(TrayTileSource(saved: "downloads") == .downloads)
    }

    @Test func arrangingWidensTheHomeAndEndsOnAnotherModule() {
        let model = makeModel()
        model.setExpanded(true)
        model.select(.notes)
        model.startArranging(drawer: true)
        #expect(model.currentFeature == .home)
        #expect(model.isArrangingHome && model.isTileDrawerOpen)
        #expect(abs(model.homeSize.width - model.geometry.expandedSize.width) < 0.5)
        model.select(.notes)
        #expect(!model.isArrangingHome && !model.isTileDrawerOpen)
        model.startArranging(drawer: false)
        model.setExpanded(false)
        #expect(!model.isArrangingHome)
    }
}

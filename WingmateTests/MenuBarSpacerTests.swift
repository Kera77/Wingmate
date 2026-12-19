import Foundation
import Testing
@testable import Wingmate

/// Spaces in the menu bar (spec MB-1…MB-6, MB-13, MB-14, MB-35…MB-38).
@MainActor
struct MenuBarSpacerTests {
    private let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
    private var space: MenuBarSpan { MenuBarSpan(frame: CGRect(x: 1000, y: 0, width: 16, height: 24), screen: screen) }

    private func place(_ id: String, left: CGFloat, on screen: CGRect? = nil) -> MenuBarIconPlace {
        let span = MenuBarSpan(frame: CGRect(x: left, y: 0, width: 30, height: 24), screen: screen ?? self.screen)
        return MenuBarIconPlace(icon: MenuBarIcon(id: id, name: id), span: span)
    }

    @Test func onlyIconsLeftOfTheSpaceAreBehindIt() {
        #expect(place("a", left: 960).isLeft(of: space))
        #expect(place("touching", left: 970).isLeft(of: space))
        #expect(!place("b", left: 1016).isLeft(of: space))
        // Read on a wider display: the same distance from its right end.
        let wide = CGRect(x: 1440, y: 0, width: 2560, height: 1440)
        #expect(place("c", left: 1440 + 2560 - 480, on: wide).isLeft(of: space))
        #expect(!place("d", left: 1440 + 2560 - 400, on: wide).isLeft(of: space))
    }

    @Test func hiddenIconsAreListedFromTheLeftOnce() {
        let icons = [place("near", left: 960), place("far", left: 900), place("far", left: 870), place("shown", left: 1100)]
        let shown = MenuBarIcon(id: "shown", name: "shown"), absent = MenuBarIcon(id: "absent", name: "absent")
        #expect(MenuBarSpacerService.iconsBehind(space, icons: icons, before: []).map(\.id) == ["far", "near"])
        // After a login: an app not started yet stays listed, one moved out does not.
        #expect(MenuBarSpacerService.iconsBehind(space, icons: icons, before: [shown, absent]).map(\.id) == ["far", "near", "absent"])
    }

    /// Moved to the right of the closed space: not hidden. A hidden one tells its old place (spec MB-38).
    @Test func iconsMacOSKeepsShowingAreNotListed() {
        let before = [place("new", left: 900), place("hidden", left: 960)]
        let after = [place("new", left: 1100), place("hidden", left: 960)]
        #expect(MenuBarSpacerService.stillShown(before: before, after: after, space: space) == ["new"])
    }

    /// Each filler stays under half of the narrowest display, together they cover the widest (spec MB-35).
    @Test func fillersCoverEveryDisplay() {
        for widths in [[1440], [2560], [1512, 2560], [3840, 800]] as [[CGFloat]] {
            let plan = MenuBarSpacerService.fillerPlan(displayWidths: widths)
            #expect(plan.width < (widths.min() ?? 0) / 2 - 20)
            #expect(CGFloat(plan.count) * plan.width >= widths.max() ?? 0)
        }
        #expect(MenuBarSpacerService.fillerPlan(displayWidths: []) == (0, 0))
    }

    /// The space's real number is not the saved one, and an icon stands right behind it (spec MB-41).
    @Test func spotBesideTheSpaceIsFound() {
        for (space, icon) in [(300.0, 301.0), (12, 443), (5000, 5000.5), (10_790, 50_000)] {
            var search = MenuBarSpotSearch(first: 443.5)
            while let spot = search.spot, !(spot > space && spot < icon) { search.missed(isLeft: spot >= icon) }
            #expect(search.spot != nil)
        }
        var endless = MenuBarSpotSearch(first: 443.5)
        var tries = 0
        while endless.spot != nil, tries < 100 {
            endless.missed(isLeft: true)
            tries += 1
        }
        #expect(tries <= 40)
    }

    /// macOS moves the space's number when an item lands right of it (spec MB-42).
    @Test func spotIsFoundWhileTheSpaceIsRenumbered() {
        var space = 300.0
        var search = MenuBarSpotSearch(first: 300.5)
        while let spot = search.spot, !(spot > space && spot < space + 0.2) {
            search.missed(isLeft: spot > space)
            if spot <= space { space += 17 }
            if space > 330 { space = 324.7 }
        }
        #expect(search.spot != nil)
    }

    @Test func thereIsOneHidingSpaceAndItsStateIsKept() {
        let defaults = UserDefaults(suiteName: "MenuBarSpacerTests-\(UUID().uuidString)") ?? .standard
        let service = MenuBarSpacerService(defaults: defaults)
        let first = service.add(hidingIcons: true)
        #expect(first.isOpen && first.style == .arrow)
        #expect(service.add(hidingIcons: true).id == first.id)
        service.setStyle(.empty, of: first.id)
        service.setOpen(false)
        let reopened = MenuBarSpacerService(defaults: defaults)
        #expect(reopened.spacers.count == 1)
        #expect(reopened.hidingSpace?.isOpen == false)
        #expect(reopened.hidingSpace?.style == .empty)
    }

    @Test func spaceSavedBeforeKeepsItsStyleAndShows() throws {
        let json = #"[{"id":"9F1C2B3A-1111-2222-3333-444455556666","style":"Line","width":"Large"}]"#
        let spacers = try JSONDecoder().decode([MenuBarSpacer].self, from: Data(json.utf8))
        #expect(spacers.first?.style == .line)
        #expect(spacers.first?.width == .large)
        #expect(spacers.first?.hidesWhenAlone == false)
        #expect(spacers.first?.hidesIcons == false)
    }

    @MainActor @Test func spacesAreKept() {
        let defaults = UserDefaults(suiteName: "MenuBarSpacerTests-\(UUID().uuidString)") ?? .standard
        let service = MenuBarSpacerService(defaults: defaults)
        let first = service.add()
        service.add()
        service.setStyle(.line, of: first.id)
        service.setWidth(.large, of: first.id)
        let reopened = MenuBarSpacerService(defaults: defaults)
        #expect(reopened.spacers.count == 2)
        #expect(reopened.spacers.first?.style == .line)
        #expect(reopened.spacers.first?.width == .large)
        reopened.remove(first.id)
        #expect(MenuBarSpacerService(defaults: defaults).spacers.count == 1)
    }
}

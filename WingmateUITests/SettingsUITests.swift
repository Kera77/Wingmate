import XCTest

/// Settings tab by tab, the tour and What's new step by step (spec U-26).
final class SettingsUITests: WingmateUITestCase {
    /// Every `SettingsTab` (WingmateTests checks that none is missing).
    static let tabs = [
        "general", "appearance", "features", "calendar", "notifications", "chats", "badges", "clipboard", "tray", "focus",
        "switcher", "screenshots", "tools", "automations", "menuBar", "permissions", "about"
    ]

    func testEverySettingsTabOpens() {
        launch()
        openNotch()
        let settings = element("top.settings")
        XCTAssertTrue(settings.waitForExistence(timeout: 5), "no Settings button")
        settings.click()
        var shown = element("settings.tab.general")
        for name in Self.tabs {
            let tab = element("settings.tab." + name)
            XCTAssertTrue(tab.waitForExistence(timeout: 5), "no \(name) tab")
            // The sidebar runs past the panel's bottom: it scrolls (under the last tab clicked) until the tab
            // is inside the page's height.
            let room = app.scrollViews.matching(NSPredicate(format: "identifier BEGINSWITH 'settings.page.'")).firstMatch.frame
            for delta in [-40.0, -40, -40, -40, -40, 40, 40, 40, 40, 40]
            where tab.frame.maxY > room.maxY || tab.frame.minY < room.minY {
                shown.scroll(byDeltaX: 0, deltaY: delta)
            }
            shown = tab
            tab.click()
            expect(element("settings.page." + name), "\(name) did not open")
            if name == "menuBar" {
                XCTAssertTrue(app.buttons["Add Hiding Space"].firstMatch.waitForExistence(timeout: 5), "no hiding space (MB-35)")
            }
        }
    }

    func testTourStepsThrough() {
        launch(["-onboarding.completed", "NO"])
        tap("Quick tour", timeout: 15)
        for _ in 0..<30 where !app.buttons["Done"].exists {
            tap("Next")
        }
        tap("Done")
        XCTAssertTrue(waitGone(app.buttons["Back"].firstMatch), "the tour did not close")
    }

    func testWhatsNewStepsThrough() {
        launch(["-whatsNew.lastVersion", "1.0.0"])
        let notice = app.staticTexts["Wingmate updated"].firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 10), "no What's new notice")
        notice.hover()
        for _ in 0..<40 where !app.buttons["Got it"].exists {
            tap("Next")
        }
        tap("Got it")
        XCTAssertTrue(waitGone(app.buttons["Got it"].firstMatch), "What's new did not close")
    }
}

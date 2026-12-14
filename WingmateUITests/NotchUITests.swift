import XCTest

/// The notch opens and closes, switches modules, and every module fills small and large sizes (spec U-26).
final class NotchUITests: WingmateUITestCase {
    /// Every `FeatureID` (WingmateTests checks that none is missing).
    static let modules = [
        "home", "myDay", "calendar", "notifications", "calculator", "notes", "reminders", "claudeUsage", "claudeChat",
        "claudeSessions", "battery", "clipboard", "tray", "music", "stats", "terminal", "tools", "weather", "appleShortcuts"
    ]

    func testOpensAndClosesOnClick() {
        launch()
        openNotch()
        desktop.hover()
        desktop.click()
        XCTAssertTrue(waitGone(panel), "the notch did not close")
        openNotch()
    }

    func testSwitchesModulesFromTheIconRow() {
        launch()
        openNotch()
        for name in ["calculator", "notes", "calendar"] {
            let icon = element("strip." + name)
            XCTAssertTrue(icon.waitForExistence(timeout: 5), "no \(name) icon")
            icon.click()
            XCTAssertTrue(element("module." + name).waitForExistence(timeout: 5), "\(name) did not open")
        }
    }

    func testEveryModuleOpensAndFillsSmallAndLarge() {
        launch()
        for name in Self.modules {
            send("open:" + name)
            let module = element("module." + name)
            XCTAssertTrue(module.waitForExistence(timeout: 5), "\(name) did not open")
            assertFilled(module, name)
            let size = module.frame.size
            resize(module, by: CGVector(dx: -260, dy: -160))
            assertFilled(module, name + " small")
            let small = module.frame.size
            XCTAssertLessThanOrEqual(small.width, size.width, "\(name) grew when made smaller")
            resize(module, by: CGVector(dx: 420, dy: 260))
            assertFilled(module, name + " large")
            XCTAssertGreaterThanOrEqual(module.frame.width, small.width, "\(name) shrank when made larger")
        }
    }

    /// Drags the open panel's bottom right corner (spec RS-1): the module page sits 20 pt in from the
    /// panel's sides and 12 pt above its bottom (NotchView+Pages).
    private func resize(_ module: XCUIElement, by offset: CGVector) {
        let corner = module.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 1)).withOffset(CGVector(dx: 16, dy: 8))
        corner.hover()
        corner.press(forDuration: 0.6, thenDragTo: corner.withOffset(offset))
    }

    /// Still there, not empty, and as wide as the panel's room for it (the page itself has its width).
    private func assertFilled(_ module: XCUIElement, _ name: String) {
        XCTAssertTrue(module.exists, "\(name) is gone")
        XCTAssertGreaterThan(module.descendants(matching: .any).count, 0, "\(name) is empty")
        XCTAssertGreaterThan(module.frame.width, 200, "\(name) is too narrow")
    }
}

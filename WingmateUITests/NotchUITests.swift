import XCTest

/// The notch opens and closes, switches modules, and every module fills small and large sizes (spec U-26).
final class NotchUITests: WingmateUITestCase {
    /// Every `FeatureID` (WingmateTests checks that none is missing).
    static let modules = [
        "home", "myDay", "calendar", "notifications", "calculator", "notes", "reminders", "claudeUsage", "claudeChat",
        "claudeSessions", "battery", "clipboard", "tray", "music", "stats", "terminal", "tools", "weather", "appleShortcuts",
        "screenTime", "search"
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
        // The empty search is only a bar, with its own test (spec SF-8).
        for name in Self.modules where name != "search" {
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

    /// Typed text finds a module, and Enter opens it (spec SF-4…SF-6).
    func testSearchFindsAndOpensAModule() {
        launch()
        send("open:search")
        let field = element("search.field")
        expect(field, "no search field")
        let module = element("module.search")
        XCTAssertLessThan(module.frame.height, 80, "more than the bar without results")
        field.click()
        field.typeText("batteries")
        expect(element("search.results"), "no results")
        XCTAssertGreaterThan(module.frame.height, 200, "no room for the results")
        field.typeText("\n")
        expect(element("module.battery"), "the found module did not open")
    }

    /// The AI module's account menu shows only with a second Claude account (spec AI-53).
    func testAccountMenuNeedsASecondClaudeAccount() {
        launch()
        send("open:claudeChat")
        expect(element("module.claudeChat"), "the AI module did not open")
        XCTAssertFalse(element("ai.account").exists, "an account menu with one account")
        send("account")
        expect(element("ai.account"), "no account menu with two accounts")
    }

    /// One click on the large Tray's bin only asks (spec FT-57); never a second one here: it empties the real Trash.
    func testEmptyTrashAsksFirst() {
        launch(["-trayLarge", "YES"])
        send("open:tray")
        let button = element("tray.emptyTrash")
        expect(button, "no Empty Trash button beside the Trash")
        button.click()
        let asking = NSPredicate(format: "label == %@", "Click again to empty")
        wait(for: [expectation(for: asking, evaluatedWith: button)], timeout: 2)
    }

    /// ⌘A picks every file, the bar's button takes them out of the Tray (spec FT-59).
    func testTraySelectionIsRemovedTogether() {
        launch()
        send("open:tray")
        send("trayFiles")
        let name = app.staticTexts.matching(
            NSPredicate(format: "value BEGINSWITH %@ OR label BEGINSWITH %@", "Wingmate UITest One", "Wingmate UITest One")
        ).firstMatch
        expect(name, "the files are not in the Tray")
        name.hover()
        app.typeKey("a", modifierFlags: .command)
        let button = element("tray.deleteSelected")
        expect(button, "no bar for the picked files")
        button.click()
        XCTAssertTrue(waitGone(name), "the picked files stayed in the Tray")
    }

    /// Several picked files have a menu of their own, and ⌘Z brings back what ⌫ took out (spec FT-65, FT-71).
    func testPickedFilesHaveAMenuAndComeBack() {
        launch()
        send("open:tray")
        send("trayFiles")
        let name = app.staticTexts.matching(
            NSPredicate(format: "value BEGINSWITH %@ OR label BEGINSWITH %@", "Wingmate UITest One", "Wingmate UITest One")
        ).firstMatch
        expect(name, "the files are not in the Tray")
        name.hover()
        app.typeKey("a", modifierFlags: .command)
        name.rightClick()
        let open = app.menuItems.matching(NSPredicate(format: "title BEGINSWITH 'Open ' AND title ENDSWITH ' Items'")).firstMatch
        expect(open, "no menu item to open them all")
        app.typeKey(.escape, modifierFlags: [])
        app.typeKey(.delete, modifierFlags: [])
        XCTAssertTrue(waitGone(name), "the picked files stayed in the Tray")
        app.typeKey("z", modifierFlags: .command)
        expect(name, "⌘Z did not bring the files back")
    }

    /// A file let go on the strip under the module leaves the Tray (spec FT-61).
    func testDraggingToTheBottomRemovesTheFile() {
        launch()
        send("open:tray")
        send("trayFiles")
        let name = app.staticTexts.matching(
            NSPredicate(format: "value BEGINSWITH %@ OR label BEGINSWITH %@", "Wingmate UITest One", "Wingmate UITest One")
        ).firstMatch
        expect(name, "the files are not in the Tray")
        // The strip opens below the panel's edge once the drag runs.
        let bottom = panel.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1)).withOffset(CGVector(dx: 0, dy: 20))
        name.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.2, thenDragTo: bottom, withVelocity: .slow, thenHoldForDuration: 0.5)
        XCTAssertTrue(waitGone(name), "the dragged file stayed in the Tray")
    }

    /// The top row's modules stand in the pill, and a click there opens one (spec D-71, D-72).
    func testPillShowsTheModules() {
        launch(["-WingmateDevExternal", "YES", "-externalStyle", "pill", "-pillModules", "YES"])
        let icon = element("pill.calendar")
        expect(icon, "no calendar icon in the pill")
        icon.click()
        expect(element("module.calendar"), "the calendar did not open from the pill")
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

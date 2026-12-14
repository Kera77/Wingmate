import XCTest

/// Starts the UI test build in its Dev window, on its own empty settings and fixed data (spec U-25, U-27).
@MainActor
class WingmateUITestCase: XCTestCase {
    private(set) var app = XCUIApplication()

    func launch(_ arguments: [String] = []) {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "YES"] + arguments
        app.launch()
        XCTAssertTrue(window.waitForExistence(timeout: 15), "the Dev window did not appear")
    }

    var window: XCUIElement { app.windows["Wingmate Dev"] }

    func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    var panel: XCUIElement { element("notch.panel") }

    /// The notch's own window over the Dev window's content (XCUITest sees it as a dialog). Clicks go
    /// through it: aimed at the Dev window, XCUITest takes it for an interrupting alert.
    var surface: XCUIElement { app.dialogs.firstMatch }

    /// The middle of the drawn notch.
    var notch: XCUICoordinate {
        surface.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: 12))
    }

    /// The window's desktop, away from the notch.
    var desktop: XCUICoordinate {
        surface.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.92))
    }

    func openNotch() {
        notch.hover()
        notch.click()
        XCTAssertTrue(panel.waitForExistence(timeout: 5), "the notch did not open")
    }

    /// A command to the test build (UITestFixtures.handle, spec U-27), then the app in front for its buttons.
    func send(_ command: String) {
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name("com.peterkereki.Wingmate.uitest.command"), object: command, deliverImmediately: true
        )
        app.activate()
    }

    /// Waits for it; when it does not come, the accessibility tree (not a screenshot) goes to the log.
    func expect(_ element: XCUIElement, _ message: String, timeout: TimeInterval = 5) {
        if !element.waitForExistence(timeout: timeout) { print(app.debugDescription) }
        XCTAssertTrue(element.exists, message)
    }

    @discardableResult
    func waitGone(_ element: XCUIElement, timeout: TimeInterval = 5) -> Bool {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element)
        return XCTWaiter().wait(for: [gone], timeout: timeout) == .completed
    }

    /// Clicks a button by its title, waiting for it first.
    func tap(_ title: String, timeout: TimeInterval = 5) {
        let button = app.buttons[title].firstMatch
        // The accessibility tree, not a screenshot, goes to the log when it is missing.
        if !button.waitForExistence(timeout: timeout) { print(app.debugDescription) }
        XCTAssertTrue(button.exists, "no \(title) button")
        button.click()
    }
}

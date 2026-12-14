import XCTest

/// The small drop-downs under the notch and beside it, with working buttons (spec U-26, CQ-10, SL-4).
final class PopUpUITests: WingmateUITestCase {
    func testPopUpsUnderTheNotch() {
        launch(["-noticePlacement", "dropDown"])
        checkPopUps(cancel: "Cancel the switch")
    }

    func testPopUpsBesideTheNotch() {
        launch(["-noticePlacement", "beside", "-hoverPreview", "YES"])
        checkPopUps(cancel: nil)
    }

    /// `cancel`: the button that stops Spencer's countdown; nil beside the notch, where it has none (SL-4).
    private func checkPopUps(cancel: String?) {
        // Claude needs you: the whole request and Allow / Deny (spec CQ-10).
        send("ask")
        XCTAssertTrue(app.staticTexts["Claude needs you"].firstMatch.waitForExistence(timeout: 5), "no Claude needs you")
        let request = app.staticTexts.containing(NSPredicate(format: "value CONTAINS 'UITestFixtures'")).firstMatch
        XCTAssertTrue(request.waitForExistence(timeout: 5), "the whole request is not shown")
        XCTAssertTrue(app.buttons["Deny"].firstMatch.exists, "no Deny")
        tap("Allow")
        XCTAssertTrue(waitGone(app.buttons["Allow"].firstMatch), "Allow did not answer")

        // Spencer's countdown: Cancel under the notch; beside it only a swipe up stops it (spec SL-4, E-51),
        // which XCUITest cannot make (its scroll has no trackpad phases), so there it is only shown.
        let countdown = showCountdown()
        if let cancel {
            tap(cancel)
            XCTAssertTrue(waitGone(countdown), "Cancel did not take it away")
        } else {
            XCTAssertFalse(app.buttons["Cancel the switch"].exists, "a Cancel beside the notch")
        }

        // A finished download (spec PV-57).
        send("download")
        XCTAssertTrue(app.staticTexts["Downloaded"].firstMatch.waitForExistence(timeout: 5), "no download notice")
    }

    private func showCountdown() -> XCUIElement {
        send("spencer")
        let countdown = app.staticTexts["Switching to Desk"].firstMatch
        XCTAssertTrue(countdown.waitForExistence(timeout: 5), "no Spencer countdown")
        countdown.hover()
        return countdown
    }
}

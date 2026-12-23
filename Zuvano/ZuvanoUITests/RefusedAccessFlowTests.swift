import XCTest

/// iOS never asks twice, so after "Don’t Allow" the access screen offers Settings instead of another prompt.
@MainActor
final class RefusedAccessFlowTests: XCTestCase {
    private let app = XCUIApplication.zuvano()

    private func addReminder() {
        app.buttons["Type text"].tap()
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        if app.otherElements["UIContinuousPathIntroductionView"].exists {
            app.otherElements["UIContinuousPathIntroductionView"].buttons["Continue"].firstMatch.tap()
        }
        editor.tap()
        editor.typeText("Remind me to call Nia tomorrow at 6 PM.")
        app.buttons["Find plans"].tap()
        let add = app.buttons["Add to Reminders"]
        XCTAssertTrue(add.waitForExistence(timeout: 15))
        add.tap()
        XCTAssertTrue(app.staticTexts["Add to Reminders?"].waitForExistence(timeout: 5))
    }

    private func discardReview() {
        app.buttons["Close"].firstMatch.tap()
        app.buttons["Discard plans"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Type text"].waitForExistence(timeout: 5))
    }

    func testRefusedAccessOffersSettings() throws {
        continueAfterFailure = false
        app.resetAuthorizationStatus(for: .reminders)
        app.launch()
        addReminder()
        app.buttons["Continue"].tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let refuse = springboard.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Don'")).firstMatch
        XCTAssertTrue(refuse.waitForExistence(timeout: 10))
        refuse.tap()
        XCTAssertTrue(app.buttons["Open Settings"].waitForExistence(timeout: 10))
        discardReview()

        // The access screen shows once per launch.
        app.terminate()
        app.launch()
        addReminder()
        XCTAssertTrue(app.staticTexts["Reminders access is off. Turn it on in Settings, then come back."].exists)
        XCTAssertFalse(app.buttons["Continue"].exists)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "Access refused"
        shot.lifetime = .keepAlways
        add(shot)

        app.buttons["Open Settings"].firstMatch.tap()
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        XCTAssertTrue(settings.wait(for: .runningForeground, timeout: 10))

        app.activate()
        XCTAssertTrue(app.staticTexts["Add to Reminders?"].waitForExistence(timeout: 5))
        app.buttons["Close"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Add to Reminders?"].waitForNonExistence(timeout: 5))
        discardReview()
        app.resetAuthorizationStatus(for: .reminders)
    }
}

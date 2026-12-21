import XCTest

/// End to end: an event saves, the reminder save fails (debug hook `-ZuvanoUITestFailReminderSaves`),
/// Try again fails again, then "Skip reminder" is confirmed and the review ends on "All set.".
/// Writes one real event to the simulator's Calendar.
@MainActor
final class SkipFailedSaveFlowTests: XCTestCase {
    private let app = XCUIApplication.zuvano()

    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// The sheet's button shares its label with the footer button underneath; take the one on top.
    private func topButton(_ label: String) -> XCUIElement {
        let matches = app.buttons.matching(NSPredicate(format: "label == %@", label)).allElementsBoundByIndex
        return matches.last { $0.isHittable } ?? app.buttons[label]
    }

    private func allowSystemPrompts() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Allow'")).firstMatch
        while allow.waitForExistence(timeout: 8) {
            allow.tap()
        }
    }

    func testSkipFailedReminder() throws {
        continueAfterFailure = false
        app.resetAuthorizationStatus(for: .calendar)
        app.resetAuthorizationStatus(for: .reminders)
        app.launchArguments += ["-ZuvanoUITestFailReminderSaves"]
        app.launch()

        app.buttons["Type text"].tap()
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        if app.otherElements["UIContinuousPathIntroductionView"].exists {
            app.otherElements["UIContinuousPathIntroductionView"].buttons["Continue"].firstMatch.tap()
        }
        editor.tap()
        editor.typeText("Let’s meet for lunch tomorrow at 1 PM at Cafe Rio. Also remind me to buy peaches tomorrow at 6 PM.")
        app.buttons["Find plans"].tap()
        let save = app.buttons["Save 2 items"]
        _ = save.waitForExistence(timeout: 20)
        capture("Review")
        XCTAssertTrue(save.exists, "Expected one event and one reminder")
        save.tap()

        XCTAssertTrue(app.staticTexts["Save your plans"].waitForExistence(timeout: 5))
        app.buttons["Continue"].tap()
        allowSystemPrompts()

        // The event saved; the reminder failed.
        XCTAssertTrue(app.staticTexts["One item left"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts["Couldn’t save to Reminders."].exists)
        XCTAssertTrue(app.staticTexts["Couldn’t add to Reminders"].exists)
        capture("One item left")

        // Try again fails again and stays put.
        app.buttons["Try again"].tap()
        XCTAssertTrue(app.staticTexts["One item left"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Skip reminder"].waitForExistence(timeout: 10))

        // Go back keeps the failure.
        app.buttons["Skip reminder"].tap()
        XCTAssertTrue(app.staticTexts["Skip this reminder?"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'won’t be added'")).firstMatch.exists)
        capture("Skip prompt")
        app.buttons["Go back"].tap()
        capture("Closing after Go back")
        XCTAssertTrue(app.staticTexts["One item left"].waitForExistence(timeout: 3))

        // Confirm the skip: the review ends on All set with only the event.
        app.buttons["Skip reminder"].tap()
        XCTAssertTrue(app.staticTexts["Skip this reminder?"].waitForExistence(timeout: 3))
        topButton("Skip reminder").tap()
        capture("Closing after Skip")
        XCTAssertTrue(app.staticTexts["All set."].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Your event is in Calendar."].exists)
        XCTAssertFalse(app.staticTexts["Buy peaches"].exists)
        try app.performAccessibilityAudit(for: XCUIAccessibilityAuditType.all.subtracting(.contrast))
        capture("All set")

        app.buttons["Done"].tap()
        XCTAssertTrue(app.staticTexts["Event saved to Calendar"].waitForExistence(timeout: 5))
    }
}

import XCTest

/// "Other time…" opens the editor, and saving from an item's page ends with a way forward.
/// Writes one reminder to the simulator's Reminders.
@MainActor
final class ReviewShortcutsFlowTests: XCTestCase {
    func testOtherTimeThenSaveFromItemPage() throws {
        continueAfterFailure = false
        let app = XCUIApplication.zuvano()
        app.resetAuthorizationStatus(for: .reminders)
        app.launch()
        app.buttons["Type text"].tap()
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        if app.otherElements["UIContinuousPathIntroductionView"].exists {
            app.otherElements["UIContinuousPathIntroductionView"].buttons["Continue"].firstMatch.tap()
        }
        editor.tap()
        editor.typeText("Remind me to call Nia tomorrow at 6 PM.")
        app.buttons["Find plans"].tap()

        // Quick time sheet → full editor.
        let time = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Time, '")).firstMatch
        XCTAssertTrue(time.waitForExistence(timeout: 12))
        time.tap()
        app.buttons["Other time…"].tap()
        let save = app.buttons["Save changes"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Apply"].exists)

        // While typing only Save stays above the keyboard.
        XCTAssertTrue(app.buttons["Cancel"].exists)
        let title = app.textFields["Title"].exists ? app.textFields["Title"] : app.textViews["Title"]
        title.tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(save.exists)
        app.buttons["Close"].firstMatch.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: 5))

        // Save from the item's page.
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Reminder. '")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Edit"].waitForExistence(timeout: 5))
        app.buttons["Add to Reminders"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Add to Reminders?"].waitForExistence(timeout: 5))
        app.buttons["Continue"].tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Allow'")).firstMatch
        XCTAssertTrue(allow.waitForExistence(timeout: 10))
        allow.tap()
        XCTAssertTrue(app.staticTexts["Added to Reminders"].waitForExistence(timeout: 10))
        app.buttons["Done"].tap()
        XCTAssertTrue(app.staticTexts["All set."].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Type text"].waitForExistence(timeout: 5))
    }
}

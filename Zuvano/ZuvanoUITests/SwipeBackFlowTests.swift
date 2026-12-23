import XCTest

/// The edge swipe goes back on pushed screens, but never drops unsaved edits.
@MainActor
final class SwipeBackFlowTests: XCTestCase {
    private let app = XCUIApplication.zuvano()

    private func swipeFromLeadingEdge() {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5))
        start.press(forDuration: 0.02, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
    }

    func testSwipeBackLeavesSettings() throws {
        continueAfterFailure = false
        app.launch()
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.buttons["Privacy"].waitForExistence(timeout: 5))
        app.buttons["Privacy"].tap()
        XCTAssertTrue(app.buttons["Privacy"].waitForNonExistence(timeout: 5))
        swipeFromLeadingEdge()
        XCTAssertTrue(app.buttons["Privacy"].waitForExistence(timeout: 5))
        swipeFromLeadingEdge()
        XCTAssertTrue(app.buttons["Type text"].waitForExistence(timeout: 5))
        // On the root the swipe must do nothing and leave navigation working.
        swipeFromLeadingEdge()
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.buttons["Privacy"].waitForExistence(timeout: 5))
    }

    func testSwipeBackKeepsUnsavedEdits() throws {
        continueAfterFailure = false
        app.launch()
        app.buttons["Type text"].tap()
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        if app.otherElements["UIContinuousPathIntroductionView"].exists {
            app.otherElements["UIContinuousPathIntroductionView"].buttons["Continue"].firstMatch.tap()
        }
        editor.tap()
        editor.typeText("Remind me to call Nia tomorrow.")
        app.buttons["Find plans"].tap()
        XCTAssertTrue(app.buttons["Add to Reminders"].waitForExistence(timeout: 12))
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Reminder. '")).firstMatch.tap()
        app.buttons["Edit"].tap()
        let save = app.buttons["Save changes"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))

        // Nothing changed yet: the swipe leaves the editor.
        swipeFromLeadingEdge()
        XCTAssertTrue(save.waitForNonExistence(timeout: 5))

        app.buttons["Edit"].tap()
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        let title = app.textFields["Title"].exists ? app.textFields["Title"] : app.textViews["Title"]
        title.tap()
        title.typeText("ZZZ")
        swipeFromLeadingEdge()
        XCTAssertFalse(save.waitForNonExistence(timeout: 2))
        XCTAssertTrue((title.value as? String)?.contains("ZZZ") == true)

        app.buttons["Close"].firstMatch.tap()
        app.buttons["Discard"].firstMatch.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: 5))

        // Leave no review behind for the next launch to restore.
        app.buttons["Back"].firstMatch.tap()
        app.buttons["Close"].firstMatch.tap()
        app.buttons["Discard plans"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Type text"].waitForExistence(timeout: 5))
    }
}

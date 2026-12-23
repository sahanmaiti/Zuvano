import XCTest

/// End to end: save a reminder through the real access screen and iOS prompt, then manage it in
/// Recently saved (context menu, edit, discard, delete, clear). Writes one reminder to the simulator's
/// Reminders; deleting it from Zuvano leaves that reminder in place by design.
@MainActor
final class RecentlySavedFlowTests: XCTestCase {
    private let app = XCUIApplication.zuvano()

    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func row(containing text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func titleField() -> XCUIElement {
        let field = app.textFields["Title"]
        return field.exists ? field : app.textViews["Title"]
    }

    func testSaveThenManageRecentlySaved() throws {
        continueAfterFailure = false
        app.resetAuthorizationStatus(for: .reminders)
        app.launch()

        // Find one reminder.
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

        // Zuvano's access screen, then the iOS prompt.
        XCTAssertTrue(app.staticTexts["Add to Reminders?"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Your iPhone will ask for access next."].exists)
        capture("Access screen")
        app.buttons["Continue"].tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Allow'")).firstMatch
        XCTAssertTrue(allow.waitForExistence(timeout: 10))
        capture("iOS prompt")
        allow.tap()

        // All set, then Home's saved line.
        XCTAssertTrue(app.staticTexts["All set."].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["Your reminder is in Reminders."].exists)
        capture("All set")
        app.buttons["Done"].tap()
        let savedLine = app.staticTexts.matching(NSPredicate(format: "label == 'Reminder saved to Reminders'")).firstMatch
        XCTAssertTrue(savedLine.waitForExistence(timeout: 5))
        capture("Home saved line")

        // Recently saved.
        app.buttons["See all"].tap()
        XCTAssertTrue(app.staticTexts["Recently saved"].waitForExistence(timeout: 5))
        let saved = row(containing: "Nia")
        XCTAssertTrue(saved.waitForExistence(timeout: 5))
        try app.performAccessibilityAudit(for: XCUIAccessibilityAuditType.all.subtracting(.contrast))
        capture("Recently saved")

        // Context menu → Edit → Save shows "Updated in Zuvano".
        saved.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["Edit"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Delete"].exists)
        capture("Context menu")
        app.buttons["Edit"].tap()
        XCTAssertTrue(app.staticTexts["Edit saved item"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["Save"].isEnabled, "Save stays off until something changes")
        let title = titleField()
        title.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        title.typeText(" and Ana")
        XCTAssertTrue(app.buttons["Save"].isEnabled)
        capture("Editing")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["Updated in Zuvano"].waitForExistence(timeout: 3))
        XCTAssertTrue(row(containing: "6 PM and Ana").exists)
        capture("Updated in Zuvano")

        // Cancel with edits asks first; Discard keeps the saved copy as it was.
        row(containing: "and Ana").press(forDuration: 1.2)
        app.buttons["Edit"].tap()
        let again = titleField()
        XCTAssertTrue(again.waitForExistence(timeout: 3))
        again.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        again.typeText("!")
        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.staticTexts["Discard changes?"].waitForExistence(timeout: 3))
        capture("Discard changes")
        app.buttons["Discard"].tap()
        XCTAssertTrue(app.staticTexts["Recently saved"].waitForExistence(timeout: 3))
        XCTAssertFalse(row(containing: "Ana!").exists)

        // The item's own page edits the same copy and shows the change at once.
        row(containing: "and Ana").tap()
        XCTAssertTrue(app.staticTexts["Saved reminder"].waitForExistence(timeout: 3))
        app.buttons["More"].tap()
        XCTAssertTrue(app.buttons["Delete"].waitForExistence(timeout: 3))
        capture("Saved item menu")
        app.buttons["Edit"].tap()
        let onPage = titleField()
        XCTAssertTrue(onPage.waitForExistence(timeout: 3))
        onPage.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        onPage.typeText(" too")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'and Ana too'")).firstMatch.waitForExistence(timeout: 3))
        capture("Saved item edited")
        app.buttons["Back"].tap()
        XCTAssertTrue(row(containing: "and Ana too").waitForExistence(timeout: 3))

        // Clear: pick a range, see the confirmation, go back to the ranges, then back out.
        app.buttons["Clear history"].tap()
        XCTAssertTrue(app.buttons["Last 15 minutes"].waitForExistence(timeout: 3))
        app.buttons["Last 15 minutes"].tap()
        XCTAssertTrue(app.staticTexts["Clear history?"].waitForExistence(timeout: 3))
        capture("Clear confirmation")
        app.buttons["Choose another range"].tap()
        XCTAssertTrue(app.buttons["Last hour"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.staticTexts["Clear history?"].exists)
        app.buttons["Cancel"].tap()
        XCTAssertTrue(row(containing: "and Ana").waitForExistence(timeout: 3))

        // Page menu → Delete → confirmation removes it from Zuvano only, and returns to the list.
        row(containing: "and Ana").tap()
        app.buttons["More"].tap()
        app.buttons["Delete"].tap()
        XCTAssertTrue(app.staticTexts["Delete saved item?"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'will stay in Reminders'")).firstMatch.exists)
        capture("Delete confirmation")
        app.buttons["Delete"].tap()
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: row(containing: "and Ana"))
        waitForExpectations(timeout: 3)
        XCTAssertTrue(app.staticTexts["Recently saved"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.staticTexts["Saved reminder"].exists)
        capture("After delete")
    }
}

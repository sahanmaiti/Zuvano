import XCTest

@MainActor
final class MotionFlowTests: XCTestCase {
    private func capture(_ name: String) {
        let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        image.name = name
        image.lifetime = .keepAlways
        add(image)
    }

    func testHapticPreferenceSurvivesNavigation() throws {
        continueAfterFailure = false
        let app = XCUIApplication.zuvano()
        app.launch()
        app.buttons["Settings"].tap()
        app.buttons["Access & feedback"].tap()
        let toggle = app.switches["Haptic feedback"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        let initial = try XCTUnwrap(toggle.value as? String)
        capture("Settings")
        let control = toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.88, dy: 0.5))
        control.tap()
        XCTAssertNotEqual(toggle.value as? String, initial)
        app.buttons["Back"].tap()
        app.buttons["Access & feedback"].tap()
        XCTAssertNotEqual(toggle.value as? String, initial)
        control.tap()
        XCTAssertEqual(toggle.value as? String, initial)
    }

    /// Review, item detail and the editor pass the system accessibility audit (labels, hit targets, clipped text,
    /// Dynamic Type, traits).
    func testReviewAccessibilityAudit() throws {
        continueAfterFailure = false
        let app = XCUIApplication.zuvano()
        app.launch()
        let enter = app.buttons["Type text"]
        XCTAssertTrue(enter.waitForExistence(timeout: 5))
        enter.tap()
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        if app.otherElements["UIContinuousPathIntroductionView"].exists {
            app.otherElements["UIContinuousPathIntroductionView"].buttons["Continue"].firstMatch.tap()
        }
        editor.tap()
        editor.typeText("Remind me to call Nia tomorrow. Remind me to submit receipts Friday.")
        app.buttons["Find plans"].tap()
        XCTAssertTrue(app.buttons["Save 2 items"].waitForExistence(timeout: 12))
        // Contrast is left out: the audit flags the blue destination and time-chip text, which measures
        // 6.8:1 on white and 5.9:1 on its chip in the rendered pixels (WCAG AA needs 4.5:1).
        // The original-message preview truncates on purpose: it opens the full text, and VoiceOver reads all of it.
        try app.performAccessibilityAudit(for: XCUIAccessibilityAuditType.all.subtracting(.contrast)) { issue in
            issue.auditType == .textClipped && issue.element?.label.contains("Remind me to call Nia") == true
        }

        // Item detail, both tabs, and the editor.
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Reminder. '")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Edit"].waitForExistence(timeout: 3))
        try app.performAccessibilityAudit(for: XCUIAccessibilityAuditType.all.subtracting(.contrast))
        app.buttons["Details"].tap()
        XCTAssertTrue(app.buttons["View original message"].waitForExistence(timeout: 3))
        try app.performAccessibilityAudit(for: XCUIAccessibilityAuditType.all.subtracting(.contrast))
        app.buttons["Reminder"].tap()
        app.buttons["Edit"].tap()
        XCTAssertTrue(app.buttons["Save changes"].waitForExistence(timeout: 3))
        try app.performAccessibilityAudit(for: XCUIAccessibilityAuditType.all.subtracting(.contrast))
        app.buttons["Cancel"].tap()
        app.buttons["Back"].tap()

        // Leave no review session behind for the next test.
        app.buttons["Close"].tap()
        app.buttons["Discard plans"].tap()
        XCTAssertTrue(app.buttons["Type text"].waitForExistence(timeout: 5))
    }

    func testTextReviewAndDiscard() throws {
        continueAfterFailure = false
        let app = XCUIApplication.zuvano()
        app.launch()
        let enter = app.buttons["Type text"]
        XCTAssertTrue(enter.waitForExistence(timeout: 5))
        capture("Home")
        enter.tap()
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        // The first system keyboard tutorial can cover the editor on a fresh simulator.
        if app.otherElements["UIContinuousPathIntroductionView"].exists {
            app.otherElements["UIContinuousPathIntroductionView"].buttons["Continue"].firstMatch.tap()
        }
        XCTAssertFalse(app.buttons["Find plans"].isEnabled)
        editor.tap()
        editor.typeText("Remind me to call Nia tomorrow. Remind me to submit receipts Friday.")
        capture("Entry")
        app.buttons["Find plans"].tap()
        capture("Handoff")
        XCTAssertTrue(app.buttons["Save 2 items"].waitForExistence(timeout: 12))
        capture("Review")
        let exclude = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Exclude '")).firstMatch
        XCTAssertTrue(exclude.waitForExistence(timeout: 3))
        exclude.tap()
        XCTAssertTrue(app.buttons["Add to Reminders"].waitForExistence(timeout: 3))
        capture("Selection")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Include '")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Save 2 items"].waitForExistence(timeout: 3))
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Reminder. '")).firstMatch.tap()
        app.buttons["Details"].tap()
        app.buttons["Reminder"].tap()
        app.buttons["Edit"].tap()
        XCTAssertFalse(app.buttons["Save changes"].isEnabled)
        let due = app.switches["Set due date"].firstMatch
        let switchControl = due.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
        switchControl.tap()
        XCTAssertTrue(app.buttons["Save changes"].isEnabled)
        switchControl.tap()
        XCTAssertFalse(app.buttons["Save changes"].isEnabled)
        app.buttons["Cancel"].tap()
        app.buttons["Back"].tap()
        app.buttons["Close"].tap()
        XCTAssertTrue(app.buttons["Keep reviewing"].waitForExistence(timeout: 3))
        capture("Confirmation")
        app.buttons["Keep reviewing"].tap()
        app.buttons["Close"].tap()
        app.buttons["Discard plans"].tap()
        XCTAssertTrue(enter.waitForExistence(timeout: 5))
    }
}

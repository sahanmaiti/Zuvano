import XCTest

/// The Tour (D3): first launch, practice edits, nothing saved, shown once, and the Settings entry points.
final class TourFlowTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testTourPracticeAndEntryPoints() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-zuvano.tourSeen", "NO"]
        app.launch()

        // Welcome
        XCTAssertTrue(app.buttons["Try the example"].waitForExistence(timeout: 5))
        try audit(app)
        app.buttons["Try the example"].tap()

        // Pick what to add: leave an item out, then add it back.
        XCTAssertTrue(app.buttons["Add 2 items"].waitForExistence(timeout: 3))
        try audit(app)
        app.buttons["Include Bring cherries"].tap()
        XCTAssertTrue(app.buttons["Add 1 item"].waitForExistence(timeout: 2))
        app.buttons["Include Bring cherries"].tap()
        XCTAssertTrue(app.buttons["Add 2 items"].waitForExistence(timeout: 2))

        // Edit example: choose a title and a time, then apply.
        row(app, "Picnic with Maya").tap()
        XCTAssertTrue(app.buttons["Apply to example"].waitForExistence(timeout: 3))
        try audit(app)
        app.buttons["Sunday picnic"].tap()
        app.buttons["Sunday at 1:00 PM"].tap()
        app.buttons["Apply to example"].tap()
        XCTAssertTrue(app.buttons["Sunday picnic, Sunday at 1:00 PM. Calendar event."].waitForExistence(timeout: 3))

        // Title field: a typed change asks before it is discarded.
        row(app, "Bring cherries").tap()
        app.buttons["Bring cherries, Sunday"].tap()
        let field = app.textFields["Title"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        XCTAssertEqual(field.value as? String, "Bring cherries")
        field.typeText(" today")
        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["Keep editing"].waitForExistence(timeout: 3))
        app.buttons["Discard"].tap()
        XCTAssertTrue(row(app, "Bring cherries,").waitForExistence(timeout: 3))

        row(app, "Bring cherries").tap()
        app.buttons["Bring cherries, Sunday"].tap()
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        XCTAssertEqual(field.value as? String, "Bring cherries")
        field.typeText(" today")
        app.buttons["Save changes"].tap()
        XCTAssertTrue(app.buttons["Bring cherries today, Sunday. Reminder."].waitForExistence(timeout: 3))

        // Now it's your turn
        app.buttons["Add 2 items"].tap()
        XCTAssertTrue(app.buttons["Go to Home"].waitForExistence(timeout: 3))
        try audit(app)
        app.buttons["Go to Home"].tap()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 3))

        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCTAssertFalse(springboard.alerts.element.exists, "The practice must never ask for Calendar or Reminders access.")

        // Shown once: a normal relaunch starts on Home.
        app.terminate()
        let relaunched = XCUIApplication()
        relaunched.launch()
        XCTAssertTrue(relaunched.buttons["Settings"].waitForExistence(timeout: 5))
        XCTAssertFalse(relaunched.buttons["Try the example"].exists)

        // Settings → View introduction, then Skip returns Home.
        relaunched.buttons["Settings"].tap()
        relaunched.buttons["View introduction"].tap()
        XCTAssertTrue(relaunched.buttons["Try the example"].waitForExistence(timeout: 3))
        relaunched.buttons["Skip"].tap()
        XCTAssertTrue(relaunched.buttons["Settings"].waitForExistence(timeout: 3))

        // Share guide → Try an example opens the practice.
        relaunched.buttons["Settings"].tap()
        relaunched.buttons["Share from other apps"].tap()
        relaunched.buttons["Try an example"].tap()
        XCTAssertTrue(relaunched.buttons["Add 2 items"].waitForExistence(timeout: 3))
        relaunched.buttons["Skip"].tap()
        XCTAssertTrue(relaunched.buttons["Settings"].waitForExistence(timeout: 3))

        // Home's first visit (nothing saved yet) → Try an example opens the practice.
        // Other UI tests may have saved items in this install; the link only shows when Recents is empty.
        if !relaunched.staticTexts["Recently saved"].exists {
            relaunched.buttons["Try an example"].tap()
            XCTAssertTrue(relaunched.buttons["Add 2 items"].waitForExistence(timeout: 3))
            relaunched.buttons["Skip"].tap()
            XCTAssertTrue(relaunched.buttons["Settings"].waitForExistence(timeout: 3))
        }
    }

    private func row(_ app: XCUIApplication, _ prefix: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
    }

    private func audit(_ app: XCUIApplication) throws {
        try app.performAccessibilityAudit(for: XCUIAccessibilityAuditType.all.subtracting(.contrast))
    }
}

//
//  ZuvanoUITests.swift
//  ZuvanoUITests
//
//  Created by Sahan Maiti on 18/09/26.
//

import XCTest

final class ZuvanoUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testExample() throws {
        // UI tests must launch the application that they test.
        let app = XCUIApplication.zuvano()
        app.launch()

        // Use XCTAssert and related functions to verify your tests produce the correct results.
        // XCUIAutomation Documentation
        // https://developer.apple.com/documentation/xcuiautomation
    }

    @MainActor
    func testSettingsShowsProductionLinksWithoutPermissionPrompts() throws {
        let app = XCUIApplication.zuvano()
        app.launch()

        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCTAssertFalse(springboard.alerts.element.exists, "Launch must not ask for Calendar, Reminders, or Photos access.")

        app.buttons["Settings"].tap()
        XCTAssertTrue(app.buttons["Appearance"].waitForExistence(timeout: 3))
        try app.performAccessibilityAudit(for: XCUIAccessibilityAuditType.all.subtracting(.contrast))
        for page in ["Privacy", "Share from other apps"] {
            app.buttons[page].tap()
            XCTAssertTrue(app.buttons["Back"].waitForExistence(timeout: 3))
            try app.performAccessibilityAudit(for: XCUIAccessibilityAuditType.all.subtracting(.contrast))
            app.buttons["Back"].tap()
        }
        app.buttons["About & support"].tap()
        XCTAssertTrue(app.links["Website"].waitForExistence(timeout: 3))
        try app.performAccessibilityAudit(for: XCUIAccessibilityAuditType.all.subtracting(.contrast))

        let titles = ["Website", "Privacy Policy", "Terms of Use", "Support", "Email support"]
        for title in titles {
            let link = app.links[title]
            if !link.waitForExistence(timeout: 2) {
                app.swipeUp()
            }
            XCTAssertTrue(link.waitForExistence(timeout: 2), "Missing Settings link: \(title)")
        }

        app.buttons["Back"].tap()
        app.buttons["Access & feedback"].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Calendar. '")).firstMatch.waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Reminders. '")).firstMatch.exists)
        try app.performAccessibilityAudit(for: XCUIAccessibilityAuditType.all.subtracting(.contrast))
        XCTAssertFalse(springboard.alerts.element.exists, "Opening Settings must not ask for Calendar, Reminders, or Photos access.")
    }

    /// Appearance (D4): the menu switches to Midnight and back to System, and the row shows the choice.
    @MainActor
    func testAppearanceOverride() throws {
        let app = XCUIApplication.zuvano()
        app.launch()
        app.buttons["Settings"].tap()
        let row = app.buttons["Appearance"]
        XCTAssertTrue(row.waitForExistence(timeout: 3))
        row.tap()
        app.buttons["Midnight"].tap()
        XCTAssertEqual(row.value as? String, "Midnight")
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "Midnight"
        shot.lifetime = .keepAlways
        add(shot)
        row.tap()
        app.buttons["System"].tap()
        XCTAssertEqual(row.value as? String, "System")
    }

    /// A picked photo waits on "Use this photo?" and is not processed when the user closes it.
    @MainActor
    func testPickedPhotoNeedsConfirmation() throws {
        let app = XCUIApplication.zuvano()
        app.launch()

        app.buttons["Photo"].tap()
        let thumbnail = pickFirstPhoto(in: app)

        XCTAssertTrue(app.staticTexts["Use this photo?"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.images["Chosen photo"].exists)
        XCTAssertTrue(app.buttons["Find plans"].isEnabled)

        // The picker opens over the preview; picking again returns to a preview, not Home.
        app.buttons["Choose another photo"].tap()
        _ = pickFirstPhoto(in: app)
        XCTAssertTrue(thumbnail.waitForNonExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Find plans"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Use this photo?"].isHittable)

        app.buttons["Close"].tap()
        XCTAssertTrue(app.buttons["Photo"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Use this photo?"].exists)
        XCTAssertFalse(app.staticTexts["Preparing…"].exists, "Closing the preview must not start processing.")
    }

    /// Taps the first photo in the system picker, which runs out of process but still appears in the app's tree.
    private func pickFirstPhoto(in app: XCUIApplication) -> XCUIElement {
        let thumbnail = app.images.matching(NSPredicate(format: "label BEGINSWITH 'Photo, '")).firstMatch
        if !thumbnail.waitForExistence(timeout: 15) {
            // At accessibility text sizes the picker's privacy banner pushes the photos below the fold.
            app.swipeUp()
        }
        XCTAssertTrue(thumbnail.waitForExistence(timeout: 10), "Photo picker did not show any photos.")
        thumbnail.tap()
        return thumbnail
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication.zuvano().launch()
        }
    }
}

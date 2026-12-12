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
        let app = XCUIApplication()
        app.launch()

        // Use XCTAssert and related functions to verify your tests produce the correct results.
        // XCUIAutomation Documentation
        // https://developer.apple.com/documentation/xcuiautomation
    }

    @MainActor
    func testSettingsShowsProductionLinksWithoutPermissionPrompts() throws {
        let app = XCUIApplication()
        app.launch()

        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCTAssertFalse(springboard.alerts.element.exists, "Launch must not ask for Calendar, Reminders, or Photos access.")

        app.buttons["Settings"].tap()

        let titles = ["Privacy Policy", "Website", "Terms of Use", "Support", "Support Email"]
        for title in titles {
            let link = app.links[title]
            if !link.waitForExistence(timeout: 2) {
                app.swipeUp()
            }
            XCTAssertTrue(link.waitForExistence(timeout: 2), "Missing Settings link: \(title)")
        }

        XCTAssertTrue(app.staticTexts["Calendar Access"].exists)
        XCTAssertTrue(app.staticTexts["Reminders Access"].exists)
        XCTAssertFalse(springboard.alerts.element.exists, "Opening Settings must not ask for Calendar, Reminders, or Photos access.")
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}

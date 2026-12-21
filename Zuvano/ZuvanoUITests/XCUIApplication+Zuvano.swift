import XCTest

extension XCUIApplication {
    /// The app with the first-launch Tour marked as seen, so flows start on Home.
    static func zuvano() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-zuvano.tourSeen", "YES"]
        return app
    }
}

import XCTest

final class FlowTests: XCTestCase {
    private func launch(_ language: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-AppleLanguages", "(\(language))", "-name", "Dana"]
        app.launch(); return app
    }
    private func shot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }
    private func walk(_ language: String) {
        let app = launch(language)
        let place = app.buttons["place.demo-hotel"]
        XCTAssertTrue(place.waitForExistence(timeout: 20)); shot(app, "\(language)-1-discover")
        place.tap(); sleep(1); shot(app, "\(language)-2-place")
        app.tabBars.buttons.element(boundBy: 1).tap()
        XCTAssertTrue(app.buttons["trips.new"].waitForExistence(timeout: 5)); shot(app, "\(language)-3-trips")
        app.buttons["trips.new"].tap()
        let title = app.textFields.firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 5)); title.tap(); title.typeText("Demo")
        app.buttons["trip.create"].tap(); sleep(2); shot(app, "\(language)-4-trip")
        XCTAssertTrue(app.staticTexts["10-14.8"].waitForExistence(timeout: 5))
    }
    func testHebrew() { walk("he") }
    func testEnglish() { walk("en") }
}

import XCTest

class SomaFuseUITestCase: XCTestCase {
    @MainActor
    static func labEntry(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        scrollTo(app, app.descendants(matching: .any).matching(identifier: identifier).firstMatch)
    }

    @MainActor
    static func scrollTo(_ app: XCUIApplication, _ element: XCUIElement) -> XCUIElement {
        for _ in 0..<8 where !element.exists { app.swipeUp() }
        return element
    }

    @MainActor
    static func openLab(_ app: XCUIApplication, mode: String, tab: String = "Lab") {
        app.tabBars.buttons[tab].tap()
        let picker = app.segmentedControls["lab-mode"]
        XCTAssertTrue(picker.waitForExistence(timeout: 5), "Lab mode picker missing")
        picker.buttons[mode].tap()
    }

    @MainActor
    static func app(language: String, locale: String, unit: String = "kilogram") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale, "-displayUnit", unit]
        app.launchEnvironment["SOMAFUSE_STORE_NAME"] = "UITest-\(UUID().uuidString)"
        return app
    }

    @MainActor
    static func expectEmptyToday(_ app: XCUIApplication, title: String, empty: String) {
        XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5), "Missing \(title) title")
        XCTAssertTrue(app.staticTexts[empty].waitForExistence(timeout: 5), "Missing empty state")
    }

    @MainActor
    static func expectScaleFallback(_ app: XCUIApplication) {
        app.buttons["weigh-scale"].firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["scale-failure"].waitForExistence(timeout: 10), "Missing scale failure")
        app.buttons["scale-manual"].tap()
        XCTAssertTrue(app.textFields["manual-weight-field"].waitForExistence(timeout: 5), "Manual path unavailable after scale failure")
        app.buttons["Cancel"].tap()
    }

    @MainActor
    static func saveReading(_ app: XCUIApplication, add: String, owner: String, typed: String) {
        app.buttons[add].firstMatch.tap()
        let field = app.textFields["manual-weight-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText(typed)
        app.switches[owner].switches.firstMatch.tap()
        app.buttons["manual-weight-save"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["latest-reading"].waitForExistence(timeout: 5), "No saved reading")
    }

    @MainActor
    static func relaunchAndExpectReading(_ app: XCUIApplication, spoken: String, source: String) {
        app.terminate()
        app.launch()
        let latest = app.descendants(matching: .any)["latest-reading"]
        XCTAssertTrue(latest.waitForExistence(timeout: 5), "Reading lost after relaunch")
        XCTAssertTrue(latest.label.contains(spoken), "Missing value and unit: \(latest.label)")
        XCTAssertTrue(latest.label.contains(source), "Missing source: \(latest.label)")
        XCTAssertFalse(app.descendants(matching: .any)["history-reading"].exists, "Reading saved more than once")
    }

    @MainActor
    static func expectTrendChart(_ app: XCUIApplication) {
        app.tabBars.buttons.element(boundBy: 1).tap()
        XCTAssertTrue(app.descendants(matching: .any)["weight-chart"].waitForExistence(timeout: 5), "Missing trend chart")
        app.tabBars.buttons.element(boundBy: 0).tap()
    }
}

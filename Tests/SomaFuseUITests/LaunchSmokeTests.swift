import XCTest

final class LaunchSmokeTests: XCTestCase {
    private static let locales = [
        (language: "en", locale: "en_US", title: "Today", empty: "No measurements yet"),
        (language: "es", locale: "es_CR", title: "Hoy", empty: "Aún no hay mediciones"),
    ]

    @MainActor
    func testLaunchesToLocalizedEmptyTodayScreen() {
        for locale in Self.locales {
            let app = Self.app(language: locale.language, locale: locale.locale, store: UUID().uuidString)
            app.launch()

            XCTAssertTrue(app.navigationBars[locale.title].waitForExistence(timeout: 5), "Missing Today title in \(locale.language)")
            XCTAssertTrue(app.staticTexts[locale.empty].waitForExistence(timeout: 5), "Missing empty state in \(locale.language)")

            app.terminate()
        }
    }

    @MainActor
    func testManualReadingIsSavedOnceAndSurvivesRelaunch() {
        let cases = [
            (language: "en", locale: "en_US", add: "Add a manual reading", owner: "This reading is mine", typed: "72.5", spoken: "72.5 kilograms", source: "Manual entry"),
            (language: "es", locale: "es_CR", add: "Agregar lectura manual", owner: "Esta lectura es mía", typed: "72,5", spoken: "72,5 kilogramos", source: "Entrada manual"),
        ]
        for entry in cases {
            let app = Self.app(language: entry.language, locale: entry.locale, store: UUID().uuidString)
            app.launch()

            app.buttons[entry.add].firstMatch.tap()
            let field = app.textFields["manual-weight-field"]
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            field.typeText(entry.typed)
            app.switches[entry.owner].switches.firstMatch.tap()
            app.buttons["manual-weight-save"].tap()

            let latest = app.descendants(matching: .any)["latest-reading"]
            XCTAssertTrue(latest.waitForExistence(timeout: 5), "No saved reading in \(entry.language)")

            app.terminate()
            app.launch()

            XCTAssertTrue(latest.waitForExistence(timeout: 5), "Reading lost after relaunch in \(entry.language)")
            XCTAssertTrue(latest.label.contains(entry.spoken), "Missing value and unit in \(entry.language): \(latest.label)")
            XCTAssertTrue(latest.label.contains(entry.source), "Missing source in \(entry.language): \(latest.label)")
            XCTAssertFalse(app.descendants(matching: .any)["history-reading"].exists, "Reading saved more than once in \(entry.language)")

            app.tabBars.buttons.element(boundBy: 1).tap()
            XCTAssertTrue(app.descendants(matching: .any)["weight-chart"].waitForExistence(timeout: 5), "Missing trend chart in \(entry.language)")

            app.terminate()
        }
    }

    @MainActor
    func testEraseAllLeavesNoReadingsAfterRelaunch() {
        let app = Self.app(language: "en", locale: "en_US", store: UUID().uuidString)
        app.launch()
        app.buttons["Add a manual reading"].firstMatch.tap()
        let field = app.textFields["manual-weight-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText("70")
        app.switches["This reading is mine"].switches.firstMatch.tap()
        app.buttons["manual-weight-save"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["latest-reading"].waitForExistence(timeout: 5))

        app.tabBars.buttons["Profile"].tap()
        app.buttons["erase-all"].tap()
        app.buttons["Erase"].firstMatch.tap()
        app.tabBars.buttons["Today"].tap()
        XCTAssertTrue(app.staticTexts["No measurements yet"].waitForExistence(timeout: 5))

        app.terminate()
        app.launch()
        XCTAssertTrue(app.staticTexts["No measurements yet"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["latest-reading"].exists)
        app.terminate()
    }

    @MainActor
    func testLabShowsBodyMassIndexWithInputsAfterHeightIsAdded() {
        let app = Self.app(language: "en", locale: "en_US", store: UUID().uuidString)
        app.launch()
        app.buttons["Add a manual reading"].firstMatch.tap()
        let field = app.textFields["manual-weight-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText("70")
        app.switches["This reading is mine"].switches.firstMatch.tap()
        app.buttons["manual-weight-save"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["latest-reading"].waitForExistence(timeout: 5))

        app.tabBars.buttons["Lab"].tap()
        XCTAssertTrue(app.staticTexts["Add your height in Profile."].waitForExistence(timeout: 5))

        app.tabBars.buttons["Profile"].tap()
        app.buttons["edit-height"].tap()
        let height = app.textFields["height-field"]
        XCTAssertTrue(height.waitForExistence(timeout: 5))
        height.tap()
        height.typeText("175")
        app.buttons["height-save"].tap()

        app.tabBars.buttons["Lab"].tap()
        XCTAssertTrue(app.staticTexts["22.9"].waitForExistence(timeout: 5))
        app.terminate()
    }

    @MainActor
    private static func app(language: String, locale: String, store: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale]
        app.launchEnvironment["SOMAFUSE_STORE_NAME"] = "UITest-\(store)"
        return app
    }
}

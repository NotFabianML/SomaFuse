import XCTest

final class TrendsUITests: SomaFuseUITestCase {
    @MainActor
    func testTrendsComparesCompositionModels() {
        let app = Self.app(language: "en", locale: "en_US")
        app.launchEnvironment["SOMAFUSE_FAKE_SCALE"] = "1"
        app.launch()

        app.tabBars.buttons["Profile"].tap()
        app.buttons["edit-height"].tap()
        let height = app.textFields["height-field"]
        XCTAssertTrue(height.waitForExistence(timeout: 5))
        height.tap()
        height.typeText("175")
        app.buttons["height-save"].tap()
        app.buttons["edit-birth-date"].tap()
        app.buttons["birth-date-save"].tap()
        XCTAssertTrue(app.buttons["edit-birth-date"].waitForExistence(timeout: 5))
        app.buttons["sex-picker"].tap()
        app.buttons["Female"].tap()

        for _ in 0..<2 {
            app.tabBars.buttons["Today"].tap()
            app.buttons["weigh-scale"].firstMatch.tap()
            XCTAssertTrue(app.buttons["scale-confirm"].waitForExistence(timeout: 10), "Fake scale reading missing")
            app.buttons["scale-confirm"].tap()
            XCTAssertTrue(app.buttons["scale-cancel"].waitForNonExistence(timeout: 5), "Scale sheet stayed open")
            XCTAssertTrue(app.descendants(matching: .any)["latest-reading"].waitForExistence(timeout: 5), "No saved reading")
        }

        app.tabBars.buttons["Trends"].tap()
        app.buttons["metric-picker"].tap()
        app.buttons["Body fat"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["legend-From your scale's app"].waitForExistence(timeout: 5), "Stock legend missing")
        XCTAssertTrue(app.descendants(matching: .any)["legend-Wu"].exists, "Wu legend missing")
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.lifetime = .keepAlways
        add(screenshot)
        app.terminate()
    }

    @MainActor
    func testTrendsShowsRangeAverageAndWorksWithoutHealth() {
        let app = Self.app(language: "en", locale: "en_US")
        app.launch()
        Self.saveReading(app, add: "Add a manual reading", owner: "This reading is mine", typed: "72.5")
        Self.saveReading(app, add: "Add a manual reading", owner: "This reading is mine", typed: "73.0")

        app.tabBars.buttons["Trends"].tap()
        let chart = app.descendants(matching: .any)["weight-chart"]
        XCTAssertTrue(chart.waitForExistence(timeout: 5), "Missing trend chart")
        let picker = app.segmentedControls["range-picker"]
        XCTAssertTrue(picker.exists, "Missing range picker")
        for range in ["1M", "3M", "1Y", "All"] {
            XCTAssertTrue(picker.buttons[range].exists, "Missing range \(range)")
        }
        picker.buttons["3M"].tap()
        let summary = app.descendants(matching: .any)["trend-summary"]
        XCTAssertTrue(summary.label.contains("since your first reading"), "Summary missing change text: \(summary.label)")
        for range in ["1M", "All"] {
            picker.buttons[range].tap()
            XCTAssertTrue(chart.waitForExistence(timeout: 5), "Chart missing for \(range)")
            let summary = chart.descendants(matching: .any).matching(NSPredicate(format: "value CONTAINS %@", "72.5 to 73, 2 values")).firstMatch
            XCTAssertTrue(summary.waitForExistence(timeout: 5), "Both readings missing for \(range)")
        }

        XCTAssertEqual(app.alerts.count, 0, "Trends must not prompt for Health")
        XCTAssertFalse(app.staticTexts["Readings after a workout"].exists, "Workout context shown without Health")
        XCTAssertFalse(app.descendants(matching: .any)["workout-flag"].exists)

        app.tabBars.buttons["Today"].tap()
        let allReadings = Self.scrollTo(app, app.descendants(matching: .any)["all-readings"].firstMatch)
        XCTAssertTrue(allReadings.exists)
        XCTAssertFalse(app.buttons["See all in Trends"].exists)
        allReadings.tap()
        XCTAssertTrue(app.navigationBars["All readings"].waitForExistence(timeout: 5))
        app.terminate()
    }

    @MainActor
    func testTrendsRestingHeartRateOverlay() {
        let app = Self.app(language: "en", locale: "en_US")
        app.launchEnvironment["SOMAFUSE_FAKE_HEALTH"] = "1"
        app.launch()
        Self.saveReading(app, add: "Add a manual reading", owner: "This reading is mine", typed: "72.5")

        app.tabBars.buttons["Trends"].tap()
        let toggle = Self.scrollTo(app, app.switches["resting-hr-toggle"])
        XCTAssertTrue(toggle.waitForExistence(timeout: 5), "Toggle missing")
        let chart = app.descendants(matching: .any)["resting-hr-chart"]
        XCTAssertFalse(chart.exists, "Overlay on by default")
        toggle.switches.firstMatch.tap()
        XCTAssertTrue(Self.scrollTo(app, chart).waitForExistence(timeout: 5), "Overlay missing")
        toggle.switches.firstMatch.tap()
        XCTAssertFalse(chart.waitForExistence(timeout: 1), "Overlay still shown")
        app.terminate()
    }

    @MainActor
    func testTrendsShowsWorkoutAndShortSleepMarkers() {
        let app = Self.app(language: "en", locale: "en_US")
        app.launchEnvironment["SOMAFUSE_FAKE_HEALTH"] = "1"
        app.launch()
        for weight in ["72.5", "73.0", "73.4"] {
            Self.saveReading(app, add: "Add a manual reading", owner: "This reading is mine", typed: weight)
        }

        app.tabBars.buttons["Trends"].tap()
        let legends = ["After a workout", "Short sleep the night before"].map {
            app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", $0)).firstMatch
        }
        for legend in legends {
            XCTAssertTrue(legend.waitForExistence(timeout: 5), "Missing legend \(legend)")
        }
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.lifetime = .keepAlways
        add(screenshot)
        app.terminate()
    }
}

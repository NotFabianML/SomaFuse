import XCTest

final class CaptureUITests: SomaFuseUITestCase {
    @MainActor
    func testProfileSetupCardCompletesProfile() {
        let app = Self.app(language: "en", locale: "en_US")
        app.launch()

        XCTAssertTrue(app.staticTexts["Set up your profile"].waitForExistence(timeout: 5), "Setup card missing")
        app.buttons["profile-setup"].tap()
        app.buttons["edit-height"].tap()
        let height = app.textFields["height-field"]
        XCTAssertTrue(height.waitForExistence(timeout: 5))
        height.tap()
        height.typeText("175")
        app.buttons["height-save"].tap()
        app.buttons["edit-birth-date"].tap()
        app.buttons["birth-date-save"].tap()
        app.buttons["sex-picker"].tap()
        app.buttons["Female"].tap()
        app.buttons["profile-setup-done"].tap()
        XCTAssertTrue(app.staticTexts["Set up your profile"].waitForNonExistence(timeout: 5), "Setup card stayed")

        Self.saveReading(app, add: "Add a manual reading", owner: "This reading is mine", typed: "70")
        Self.openLab(app, mode: "Technical")
        XCTAssertFalse(app.staticTexts["Add your height in Profile."].exists, "Lab still asks for height")
    }

    @MainActor
    func testReadingDetailShowsWatchContext() {
        let app = Self.app(language: "en", locale: "en_US")
        app.launchEnvironment["SOMAFUSE_FAKE_HEALTH"] = "1"
        app.launch()

        Self.saveReading(app, add: "Add a manual reading", owner: "This reading is mine", typed: "70")
        let latest = app.descendants(matching: .any)["latest-reading"]
        XCTAssertTrue(latest.waitForExistence(timeout: 5), "No saved reading")
        XCTAssertTrue(app.descendants(matching: .any)["context-strip"].waitForExistence(timeout: 5), "Context strip missing")
        latest.tap()
        XCTAssertTrue(app.descendants(matching: .any)["reading-detail"].waitForExistence(timeout: 5), "Detail missing")
        for id in ["context-sleep", "context-hrv", "context-resting-hr", "context-wrist-temperature"] {
            XCTAssertTrue(app.descendants(matching: .any)[id].waitForExistence(timeout: 5), "Missing \(id)")
        }
        app.terminate()
    }

    @MainActor
    func testFakeScaleWeighInShowsImpedanceEstimates() {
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

        app.tabBars.buttons["Today"].tap()
        app.buttons["weigh-scale"].firstMatch.tap()
        XCTAssertTrue(app.buttons["scale-confirm"].waitForExistence(timeout: 10), "Fake scale reading missing")
        app.buttons["scale-confirm"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["scale-saved"].waitForExistence(timeout: 5), "Saved state missing")
        XCTAssertTrue(app.buttons["scale-cancel"].waitForNonExistence(timeout: 5), "Scale sheet stayed open")
        let latest = app.descendants(matching: .any)["latest-reading"]
        XCTAssertTrue(latest.waitForExistence(timeout: 5), "No saved reading")
        XCTAssertTrue(latest.label.contains("70 kilograms"), "Missing scale value: \(latest.label)")

        Self.openLab(app, mode: "Summary")
        for kind in ["bodyScore", "muscleMass", "protein", "visceralFat", "boneMass", "metabolicAge", "bodyType"] {
            let card = Self.scrollTo(app, app.descendants(matching: .any)["summary-card-\(kind)"])
            XCTAssertTrue(card.waitForExistence(timeout: 5), "\(kind) card missing")
            XCTAssertTrue(card.label.contains("From your scale's app"), "\(kind) lacks stock row: \(card.label)")
            XCTAssertFalse(card.label.contains("Not available yet"), "\(kind) unavailable: \(card.label)")
        }
        let fatFree = Self.scrollTo(app, app.descendants(matching: .any)["summary-card-fatFreeMass"])
        XCTAssertTrue(fatFree.waitForExistence(timeout: 5), "Fat-free mass card missing")
        XCTAssertTrue(fatFree.label.contains("Wu") && fatFree.label.contains("Matias"), "Missing equal rows: \(fatFree.label)")
        XCTAssertFalse(fatFree.label.contains("From your scale's app"), "Stock lean body mass appeared in Summary: \(fatFree.label)")

        Self.openLab(app, mode: "Technical")
        let wu = Self.labEntry(app, "lab-entry-wu-2015-ffm")
        XCTAssertTrue(wu.waitForExistence(timeout: 5))
        XCTAssertFalse(wu.label.contains("Unavailable"), "Fat-free mass unavailable: \(wu.label)")
        app.terminate()
    }

    @MainActor
    func testSwipeDeleteOnTodayAndDeleteAll() {
        let app = Self.app(language: "en", locale: "en_US")
        app.launch()
        Self.saveReading(app, add: "Add a manual reading", owner: "This reading is mine", typed: "70")
        Self.saveReading(app, add: "Add a manual reading", owner: "This reading is mine", typed: "71")
        Self.saveReading(app, add: "Add a manual reading", owner: "This reading is mine", typed: "72")

        let history = app.descendants(matching: .any)["history-reading"].firstMatch
        XCTAssertTrue(history.waitForExistence(timeout: 5))
        history.swipeLeft()
        app.buttons["Delete"].firstMatch.tap()
        app.buttons["Delete"].firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["latest-reading"].waitForExistence(timeout: 5), "Today lost its readings")

        app.buttons["all-readings"].tap()
        let row = app.descendants(matching: .any)["history-reading"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.swipeLeft()
        app.buttons["Delete"].firstMatch.tap()
        app.buttons["Delete"].firstMatch.tap()
        XCTAssertTrue(app.buttons["readings-delete-all"].waitForExistence(timeout: 5))
        app.buttons["readings-delete-all"].tap()
        let confirm = app.buttons["readings-delete-all-confirm"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(app.staticTexts["No measurements yet"].waitForExistence(timeout: 5), "Readings remained")
    }

    @MainActor
    func testSpanishReadingIsSavedOnceAndSurvivesRelaunch() {
        let app = Self.app(language: "es", locale: "es_CR")
        app.launch()
        Self.expectEmptyToday(app, title: "Hoy", empty: "Aún no hay mediciones")

        Self.saveReading(app, add: "Agregar lectura manual", owner: "Esta lectura es mía", typed: "72,5")
        Self.relaunchAndExpectReading(app, spoken: "72,5 kilogramos", source: "Entrada manual")
        Self.expectTrendChart(app)

        app.tabBars.buttons["Perfil"].tap()
        app.buttons["edit-birth-date"].tap()
        app.buttons["birth-date-save"].tap()
        XCTAssertTrue(app.buttons["edit-birth-date"].waitForExistence(timeout: 5) && !app.buttons["edit-birth-date"].label.contains("Sin definir"), "Birth date not shown")
        app.buttons["sex-picker"].tap()
        app.buttons["Femenino"].tap()
        XCTAssertTrue(app.buttons["sex-picker"].label.contains("Femenino"), "Sex not shown")

        Self.openLab(app, mode: "Técnico", tab: "Laboratorio")
        XCTAssertTrue(Self.labEntry(app, "lab-entry-wu-2015-ffm").label.contains("Estimación de investigación sin verificar"), "Unverified label missing")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Necesita una lectura de la báscula con impedancia")).firstMatch.waitForExistence(timeout: 3), "Fat-free mass impedance need missing")
        app.terminate()
    }

    @MainActor
    func testPoundsDisplayUnitDrivesEntryRowsAndHeight() {
        let app = Self.app(language: "en", locale: "en_US", unit: "pound")
        app.launch()
        Self.saveReading(app, add: "Add a manual reading", owner: "This reading is mine", typed: "154")
        let latest = app.descendants(matching: .any)["latest-reading"]
        XCTAssertTrue(latest.label.contains("154 pounds"), "Missing pounds: \(latest.label)")
        app.tabBars.buttons["Profile"].tap()
        app.buttons["edit-height"].tap()
        let feet = app.textFields["height-feet"]
        XCTAssertTrue(feet.waitForExistence(timeout: 5), "Missing feet field")
        feet.tap()
        feet.typeText("5")
        app.textFields["height-inches"].tap()
        app.textFields["height-inches"].typeText("9")
        app.buttons["height-save"].tap()
        XCTAssertTrue(app.buttons["edit-height"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["edit-height"].label.contains("5 ft 9 in"), "Missing imperial height: \(app.buttons["edit-height"].label)")
        Self.openLab(app, mode: "Summary")
        let reference = Self.scrollTo(app, app.descendants(matching: .any)["summary-card-referenceWeight"])
        XCTAssertTrue(reference.waitForExistence(timeout: 5) && reference.label.contains("lb"), "Mass card not in pounds")
        reference.tap()
        let detail = Self.labEntry(app, "lab-entry-bmi-22-reference-weight")
        XCTAssertTrue(detail.waitForExistence(timeout: 5) && detail.label.contains("lb"), "Mass detail not in pounds")
        app.terminate()
    }
}

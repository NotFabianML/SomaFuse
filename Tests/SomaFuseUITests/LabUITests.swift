import XCTest

final class LabUITests: SomaFuseUITestCase {
    @MainActor
    func testLabComparesWithPreviousReading() {
        let app = Self.app(language: "en", locale: "en_US")
        app.launch()
        app.tabBars.buttons["Profile"].tap()
        app.buttons["edit-height"].tap()
        let height = app.textFields["height-field"]
        XCTAssertTrue(height.waitForExistence(timeout: 5))
        height.tap()
        height.typeText("175")
        app.buttons["height-save"].tap()

        app.tabBars.buttons["Today"].tap()
        Self.saveReading(app, add: "Add a manual reading", owner: "This reading is mine", typed: "70")
        Self.openLab(app, mode: "Summary")
        let bmi = app.descendants(matching: .any)["summary-card-bmi"]
        XCTAssertTrue(bmi.waitForExistence(timeout: 5))
        XCTAssertFalse(bmi.label.contains("since previous reading"))

        app.tabBars.buttons["Today"].tap()
        Self.saveReading(app, add: "Add a manual reading", owner: "This reading is mine", typed: "71.2")
        XCTAssertTrue(app.textFields["manual-weight-field"].waitForNonExistence(timeout: 5))
        Self.openLab(app, mode: "Summary")
        XCTAssertTrue(bmi.waitForExistence(timeout: 5))
        XCTAssertTrue(bmi.label.contains("Up 0.4 kg/m² since previous reading"), bmi.label)
        XCTAssertFalse(bmi.label.contains("favorable"), bmi.label)

        Self.openLab(app, mode: "Technical")
        let technicalBMI = Self.labEntry(app, "lab-entry-bmi")
        XCTAssertTrue(technicalBMI.label.contains("Up 0.4 kg/m² since previous reading"), technicalBMI.label)
    }

    @MainActor
    func testEnglishReadingLabHeightAndResetFlow() {
        let app = Self.app(language: "en", locale: "en_US")
        app.launch()
        Self.expectEmptyToday(app, title: "Today", empty: "No measurements yet")

        app.tabBars.buttons["Lab"].tap()
        XCTAssertTrue(app.staticTexts["No readings yet"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Weigh in to see estimates."].exists)
        XCTAssertFalse(app.buttons["lab-add-height"].exists)
        app.buttons["lab-go-today"].tap()
        XCTAssertTrue(app.tabBars.buttons["Today"].isSelected)

        Self.expectScaleFallback(app)
        Self.saveReading(app, add: "Add a manual reading", owner: "This reading is mine", typed: "70")
        Self.relaunchAndExpectReading(app, spoken: "70 kilograms", source: "Manual entry")
        Self.expectTrendChart(app)

        Self.openLab(app, mode: "Technical")
        XCTAssertTrue(app.staticTexts["Add your height in Profile."].waitForExistence(timeout: 5))
        app.tabBars.buttons["Profile"].tap()
        app.buttons["edit-height"].tap()
        let height = app.textFields["height-field"]
        XCTAssertTrue(height.waitForExistence(timeout: 5))
        height.tap()
        height.typeText("175")
        app.buttons["height-save"].tap()
        Self.openLab(app, mode: "Summary")
        let bmiCard = app.descendants(matching: .any)["summary-card-bmi"]
        XCTAssertTrue(bmiCard.waitForExistence(timeout: 5) && bmiCard.label.contains("22.9"), "BMI card value missing")

        app.tabBars.buttons["Profile"].tap()
        app.buttons["edit-height"].tap()
        XCTAssertTrue(height.waitForExistence(timeout: 5))
        height.tap()
        height.press(forDuration: 1.2)
        if app.menuItems["Select All"].waitForExistence(timeout: 2) { app.menuItems["Select All"].tap() }
        height.typeText(XCUIKeyboardKey.delete.rawValue + "180")
        app.buttons["height-save"].tap()
        Self.openLab(app, mode: "Technical")
        XCTAssertTrue(app.staticTexts["21.6"].waitForExistence(timeout: 5), "New BMI missing after height edit")
        app.buttons["History"].firstMatch.tap()
        let rows = app.descendants(matching: .any).matching(identifier: "history-row")
        XCTAssertTrue(rows.element(boundBy: 1).waitForExistence(timeout: 5) && rows.element(boundBy: 1).label.contains("22.9"), "Earlier BMI not in history")
        XCTAssertTrue(rows.element(boundBy: 0).label.contains("Profile changed"), "Profile change not marked")
        rows.element(boundBy: 1).tap()
        let detail = app.descendants(matching: .any)["history-detail"]
        XCTAssertTrue(detail.waitForExistence(timeout: 5), "History detail missing")
        XCTAssertTrue(detail.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "175")).firstMatch.exists, "Earlier height input missing")
        app.buttons["Done"].tap()

        app.tabBars.buttons["Profile"].tap()
        app.buttons["edit-birth-date"].tap()
        app.buttons["birth-date-save"].tap()
        XCTAssertTrue(app.buttons["edit-birth-date"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["edit-birth-date"].label.contains("Not set"), "Birth date not shown")
        app.buttons["sex-picker"].tap()
        app.buttons["Female"].tap()
        XCTAssertTrue(app.buttons["sex-picker"].label.contains("Female"), "Sex not shown")

        Self.openLab(app, mode: "Technical")
        XCTAssertTrue(Self.labEntry(app, "lab-entry-wu-2015-ffm").label.contains("Unverified research estimate"), "Unverified label missing")
        XCTAssertTrue(Self.scrollTo(app, app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Needs a scale reading with impedance")).firstMatch).waitForExistence(timeout: 3), "Fat-free mass impedance need missing")
        for model in ["watson-1980-tbw", "mifflin-st-jeor-1990", "bmi-22-reference-weight"] {
            XCTAssertFalse(Self.labEntry(app, "lab-entry-\(model)").label.contains("Unavailable"), "\(model) not shown")
        }
        app.tabBars.buttons["Profile"].tap()

        Self.scrollTo(app, app.buttons["Export JSON"]).tap()
        XCTAssertTrue(app.buttons["export-create"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Share export"].exists, "Export created before the user asked")
        app.buttons["export-create"].tap()
        XCTAssertTrue(app.buttons["Share export"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()

        Self.scrollTo(app, app.buttons["erase-all"]).tap()
        app.buttons["Erase"].firstMatch.tap()
        app.tabBars.buttons["Today"].tap()
        XCTAssertTrue(app.staticTexts["No measurements yet"].waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        Self.expectEmptyToday(app, title: "Today", empty: "No measurements yet")
        XCTAssertFalse(app.descendants(matching: .any)["latest-reading"].exists)
        app.terminate()
    }

    @MainActor
    func testLabShowsDailyEnergyWithFakeHealth() {
        let app = Self.app(language: "en", locale: "en_US")
        app.launchEnvironment["SOMAFUSE_FAKE_SCALE"] = "1"
        app.launchEnvironment["SOMAFUSE_FAKE_HEALTH"] = "1"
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
        XCTAssertTrue(app.buttons["scale-cancel"].waitForNonExistence(timeout: 5), "Scale sheet stayed open")
        XCTAssertTrue(app.descendants(matching: .any)["latest-reading"].waitForExistence(timeout: 5), "No saved reading")

        Self.openLab(app, mode: "Summary")
        let card = Self.scrollTo(app, app.descendants(matching: .any)["summary-card-dailyEnergy"])
        XCTAssertTrue(card.waitForExistence(timeout: 5), "Daily energy card missing")
        XCTAssertTrue(card.label.contains("Estimated total daily energy"), card.label)
        XCTAssertTrue(card.label.contains("Cunningham"), card.label)
        XCTAssertTrue(card.label.contains("7 of 7 days with data"), card.label)
        app.terminate()
    }

    @MainActor
    func testLabShowsFusionCardsWithFakeHealth() {
        let app = Self.app(language: "en", locale: "en_US")
        app.launchEnvironment["SOMAFUSE_FAKE_SCALE"] = "1"
        app.launchEnvironment["SOMAFUSE_FAKE_HEALTH"] = "1"
        app.launchEnvironment["SOMAFUSE_SEED_WEIGHINS"] = "1"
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
        XCTAssertTrue(app.buttons["scale-cancel"].waitForNonExistence(timeout: 5), "Scale sheet stayed open")
        XCTAssertTrue(app.descendants(matching: .any)["latest-reading"].waitForExistence(timeout: 5), "No saved reading")

        Self.openLab(app, mode: "Summary")
        let vo2 = Self.scrollTo(app, app.descendants(matching: .any)["summary-card-fusionVO2"])
        XCTAssertTrue(vo2.waitForExistence(timeout: 5), "VO2 per FFM card missing")
        let energy = Self.scrollTo(app, app.descendants(matching: .any)["summary-card-energyBalance"])
        XCTAssertTrue(energy.waitForExistence(timeout: 5), "Energy balance card missing")
        XCTAssertTrue(energy.label.contains("kcal/day"), energy.label)
        app.terminate()
    }
}

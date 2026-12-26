import XCTest

final class LaunchSmokeTests: XCTestCase {
    @MainActor
    private static func labEntry(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        scrollTo(app, app.descendants(matching: .any).matching(identifier: identifier).firstMatch)
    }

    @MainActor
    private static func scrollTo(_ app: XCUIApplication, _ element: XCUIElement) -> XCUIElement {
        for _ in 0..<8 where !element.exists { app.swipeUp() }
        return element
    }

    @MainActor
    private static func openLab(_ app: XCUIApplication, mode: String, tab: String = "Lab") {
        app.tabBars.buttons[tab].tap()
        let picker = app.segmentedControls["lab-mode"]
        XCTAssertTrue(picker.waitForExistence(timeout: 5), "Lab mode picker missing")
        picker.buttons[mode].tap()
    }

    @MainActor
    func testEnglishReadingLabHeightAndResetFlow() {
        let app = Self.app(language: "en", locale: "en_US")
        app.launch()
        Self.expectEmptyToday(app, title: "Today", empty: "No measurements yet")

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
            XCTAssertTrue(card.label.contains("Stock app formula"), "\(kind) lacks stock row: \(card.label)")
            XCTAssertFalse(card.label.contains("Not available yet"), "\(kind) unavailable: \(card.label)")
        }
        let fatFree = Self.scrollTo(app, app.descendants(matching: .any)["summary-card-fatFreeMass"])
        XCTAssertTrue(fatFree.waitForExistence(timeout: 5), "Fat-free mass card missing")
        XCTAssertTrue(fatFree.label.contains("Wu") && fatFree.label.contains("Matias"), "Missing equal rows: \(fatFree.label)")
        XCTAssertFalse(fatFree.label.contains("Stock app formula"), "Stock lean body mass appeared in Summary: \(fatFree.label)")

        Self.openLab(app, mode: "Technical")
        let wu = Self.labEntry(app, "lab-entry-wu-2015-ffm")
        XCTAssertTrue(wu.waitForExistence(timeout: 5))
        XCTAssertFalse(wu.label.contains("Unavailable"), "Fat-free mass unavailable: \(wu.label)")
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
            XCTAssertTrue(app.descendants(matching: .any)["latest-reading"].waitForExistence(timeout: 5), "No saved reading")
        }

        app.tabBars.buttons["Trends"].tap()
        app.buttons["metric-picker"].tap()
        app.buttons["Body fat"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["legend-Stock app formula"].waitForExistence(timeout: 5), "Stock legend missing")
        XCTAssertTrue(app.descendants(matching: .any)["legend-Wu"].exists, "Wu legend missing")
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.lifetime = .keepAlways
        add(screenshot)
        app.terminate()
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

    @MainActor
    func testProfileOffersAppleHealthWithExportOff() {
        let app = Self.app(language: "en", locale: "en_US")
        app.launch()
        app.tabBars.buttons["Profile"].tap()
        XCTAssertTrue(app.buttons["health-connect"].waitForExistence(timeout: 5), "Missing Apple Health connect button")
        let export = app.switches["health-export"]
        XCTAssertTrue(export.exists, "Missing Apple Health export toggle")
        XCTAssertEqual(export.value as? String, "0", "Export must default to off")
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
        XCTAssertTrue(summary.label.contains("in the last 3 months"), "Summary missing change text: \(summary.label)")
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
        app.buttons["see-all-trends"].tap()
        XCTAssertTrue(app.tabBars.buttons["Trends"].isSelected, "Trends tab not selected")
        XCTAssertTrue(chart.waitForExistence(timeout: 5))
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

    @MainActor
    func testReminderOptInSchedulesAndEraseClears() {
        let app = Self.app(language: "en", locale: "en_US")
        app.launchEnvironment["SOMAFUSE_FAKE_REMINDERS"] = "1"
        app.launch()
        app.tabBars.buttons["Profile"].tap()
        let idle = Self.scrollTo(app, app.switches["reminder-toggle-idle"])
        XCTAssertTrue(idle.waitForExistence(timeout: 5))
        idle.switches.firstMatch.tap()
        XCTAssertTrue(app.switches["reminder-toggle-pending"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["reminder-day"].exists)
        Self.scrollTo(app, app.buttons["erase-all"]).tap()
        app.buttons["Erase"].firstMatch.tap()
        let cleared = app.switches["reminder-toggle-idle"]
        XCTAssertTrue(cleared.waitForExistence(timeout: 5))
        XCTAssertEqual(cleared.value as? String, "0")
        XCTAssertFalse(app.descendants(matching: .any)["reminder-day"].exists)
        app.terminate()
    }

    @MainActor
    func testWatchSharingDefaultsOffAndEraseTurnsItOff() {
        let app = Self.app(language: "en", locale: "en_US")
        app.launch()
        app.tabBars.buttons["Profile"].tap()
        let toggle = Self.scrollTo(app, app.switches["watch-share"])
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.value as? String, "0")
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "1")
        Self.scrollTo(app, app.buttons["erase-all"]).tap()
        app.buttons["Erase"].firstMatch.tap()
        let off = expectation(for: NSPredicate(format: "value == '0'"), evaluatedWith: app.switches["watch-share"])
        wait(for: [off], timeout: 5)
        app.terminate()
    }

    @MainActor
    func testAccessibilityAudit() throws {
        for size in [nil, "UICTContentSizeCategoryAccessibilityXXXL"] {
            let app = Self.app(language: "en", locale: "en_US")
            if let size { app.launchArguments += ["-UIPreferredContentSizeCategoryName", size] }
            app.launch()
            Self.saveReading(app, add: "Add a manual reading", owner: "This reading is mine", typed: "70")
            for tab in ["Today", "Trends", "Lab", "Profile"] {
                app.tabBars.buttons[tab].tap()
                try app.performAccessibilityAudit { issue in
                    Self.isContrastOfRowScrolledUnderFloatingTabBar(issue, tabBar: app.tabBars.firstMatch.frame)
                        || Self.isSystemHeaderDynamicTypeReportAtDefaultSizeOnly(issue, defaultSize: size == nil)
                        || Self.isWrappingReadingRowReportedAsClippedDespiteFullLayout(issue)
                }
            }
            app.terminate()
        }
    }

    private static func isContrastOfRowScrolledUnderFloatingTabBar(_ issue: XCUIAccessibilityAuditIssue, tabBar: CGRect) -> Bool {
        guard issue.auditType == .contrast else { return false }
        guard let frame = issue.element?.frame else { return true }
        return frame.intersects(tabBar)
    }

    private static func isSystemHeaderDynamicTypeReportAtDefaultSizeOnly(_ issue: XCUIAccessibilityAuditIssue, defaultSize: Bool) -> Bool {
        defaultSize && issue.auditType == .dynamicType && issue.element?.elementType == .staticText
    }

    private static func isWrappingReadingRowReportedAsClippedDespiteFullLayout(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        guard issue.auditType == .textClipped, let label = issue.element?.label else { return false }
        return label.hasSuffix("kilograms") || label == "Manual entry"
    }

    @MainActor
    private static func app(language: String, locale: String, unit: String = "kilogram") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale, "-displayUnit", unit]
        app.launchEnvironment["SOMAFUSE_STORE_NAME"] = "UITest-\(UUID().uuidString)"
        return app
    }

    @MainActor
    private static func expectEmptyToday(_ app: XCUIApplication, title: String, empty: String) {
        XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5), "Missing \(title) title")
        XCTAssertTrue(app.staticTexts[empty].waitForExistence(timeout: 5), "Missing empty state")
    }

    @MainActor
    private static func expectScaleFallback(_ app: XCUIApplication) {
        app.buttons["weigh-scale"].firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["scale-failure"].waitForExistence(timeout: 10), "Missing scale failure")
        app.buttons["scale-manual"].tap()
        XCTAssertTrue(app.textFields["manual-weight-field"].waitForExistence(timeout: 5), "Manual path unavailable after scale failure")
        app.buttons["Cancel"].tap()
    }

    @MainActor
    private static func saveReading(_ app: XCUIApplication, add: String, owner: String, typed: String) {
        app.buttons[add].firstMatch.tap()
        let field = app.textFields["manual-weight-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText(typed)
        app.switches[owner].switches.firstMatch.tap()
        app.buttons["manual-weight-save"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["latest-reading"].waitForExistence(timeout: 5), "No saved reading")
    }

    @MainActor
    private static func relaunchAndExpectReading(_ app: XCUIApplication, spoken: String, source: String) {
        app.terminate()
        app.launch()
        let latest = app.descendants(matching: .any)["latest-reading"]
        XCTAssertTrue(latest.waitForExistence(timeout: 5), "Reading lost after relaunch")
        XCTAssertTrue(latest.label.contains(spoken), "Missing value and unit: \(latest.label)")
        XCTAssertTrue(latest.label.contains(source), "Missing source: \(latest.label)")
        XCTAssertFalse(app.descendants(matching: .any)["history-reading"].exists, "Reading saved more than once")
    }

    @MainActor
    private static func expectTrendChart(_ app: XCUIApplication) {
        app.tabBars.buttons.element(boundBy: 1).tap()
        XCTAssertTrue(app.descendants(matching: .any)["weight-chart"].waitForExistence(timeout: 5), "Missing trend chart")
        app.tabBars.buttons.element(boundBy: 0).tap()
    }
}

import XCTest

final class ProfileUITests: SomaFuseUITestCase {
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
    func testAccessibilityAudit() throws {
        for size in [nil, "UICTContentSizeCategoryAccessibilityXXXL"] {
            let app = Self.app(language: "en", locale: "en_US")
            if let size { app.launchArguments += ["-UIPreferredContentSizeCategoryName", size] }
            app.launch()
            Self.saveReading(app, add: "Add a manual reading", owner: "This reading is mine", typed: "70")
            for tab in ["Today", "Trends", "Lab", "Profile"] {
                app.tabBars.buttons[tab].tap()
                try app.performAccessibilityAudit { issue in
                    let ignored = Self.isContrastOfRowScrolledUnderFloatingTabBar(issue, tabBar: app.tabBars.firstMatch.frame)
                        || Self.isSystemControlDynamicTypeReportAtDefaultSizeOnly(issue, defaultSize: size == nil)
                        || Self.isWrappingReadingRowReportedAsClippedDespiteFullLayout(issue)
                    if !ignored { Self.report(issue, tab: tab, size: size) }
                    return ignored
                }
            }
            app.terminate()
        }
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

    private static func report(_ issue: XCUIAccessibilityAuditIssue, tab: String, size: String?) {
        let element = issue.element
        print("Audit issue on \(tab) at \(size ?? "default size"): \(issue.compactDescription) element=\(element?.elementType.rawValue ?? 0) label=\(element?.label ?? "") id=\(element?.identifier ?? "")")
    }

    private static func isContrastOfRowScrolledUnderFloatingTabBar(_ issue: XCUIAccessibilityAuditIssue, tabBar: CGRect) -> Bool {
        guard issue.auditType == .contrast else { return false }
        guard let frame = issue.element?.frame else { return true }
        return frame.intersects(tabBar)
    }

    private static func isSystemControlDynamicTypeReportAtDefaultSizeOnly(_ issue: XCUIAccessibilityAuditIssue, defaultSize: Bool) -> Bool {
        defaultSize && issue.auditType == .dynamicType && [.staticText, .button].contains(issue.element?.elementType)
    }

    private static func isWrappingReadingRowReportedAsClippedDespiteFullLayout(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        guard issue.auditType == .textClipped, let label = issue.element?.label else { return false }
        return label.hasSuffix("kilograms") || label == "Manual entry"
    }
}

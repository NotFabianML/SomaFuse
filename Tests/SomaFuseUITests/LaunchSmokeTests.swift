import XCTest

final class LaunchSmokeTests: XCTestCase {
    @MainActor
    func testLaunchesToLocalizedEmptyTodayScreen() {
        let app = XCUIApplication()
        for (language, locale, title, emptyMessage) in [
            ("en", "en_US", "Today", "No measurements yet"),
            ("es", "es_CR", "Hoy", "Aún no hay mediciones"),
        ] {
            app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale]
            app.launch()

            XCTAssertTrue(app.navigationBars[title].exists, "Missing Today title in \(language)")
            XCTAssertTrue(app.staticTexts[emptyMessage].exists, "Missing empty state in \(language)")

            app.terminate()
        }
    }
}

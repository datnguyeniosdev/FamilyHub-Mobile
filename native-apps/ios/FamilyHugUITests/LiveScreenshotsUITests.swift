import XCTest

/// Manual helper, skipped unless FH_SHOT_DIR is set (run with TEST_RUNNER_FH_SHOT_DIR, TEST_RUNNER_FH_SHOT_PHONE):
/// signs in to the real server through the UI and saves Home, Family, Routines and Settings as live-*.png.
final class LiveScreenshotsUITests: XCTestCase {
    func testSaveLiveScreenshots() throws {
        let env = ProcessInfo.processInfo.environment
        guard let dir = env["FH_SHOT_DIR"], let phone = env["FH_SHOT_PHONE"] else { throw XCTSkip("FH_SHOT_DIR not set") }
        let app = XCUIApplication()
        app.launchArguments = ["-fhLang", "vi", "-fhFreshSession", "-fhResetOnboarding"]
        app.launch()
        XCTAssertTrue(app.buttons["Bỏ qua"].waitForExistence(timeout: 10)); app.buttons["Bỏ qua"].tap()
        XCTAssertTrue(app.buttons["Tôi đã có tài khoản"].waitForExistence(timeout: 10)); app.buttons["Tôi đã có tài khoản"].tap()
        let id = app.textFields.element(boundBy: 0)
        XCTAssertTrue(id.waitForExistence(timeout: 10)); id.tap(); id.typeText(phone)
        let pw = app.secureTextFields.element(boundBy: 0); pw.tap(); pw.typeText("familyhug1")
        app.buttons["Đăng nhập"].firstMatch.tap()
        XCTAssertTrue(app.tabBars.buttons.element(boundBy: 3).waitForExistence(timeout: 20), "signed in")
        // The system "Save Password?" sheet is not ours: dismiss it with Not Now so it does not cover the screens.
        let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for b in [app.buttons["Not Now"], sb.buttons["Not Now"], app.buttons["Lúc khác"], sb.buttons["Lúc khác"]] where b.waitForExistence(timeout: 4) { b.tap(); break }
        func shot(_ name: String, tab: Int) {
            app.tabBars.buttons.element(boundBy: tab).tap()
            Thread.sleep(forTimeInterval: 4)
            try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/live-\(name).png"))
        }
        shot("home", tab: 0); shot("routines", tab: 1); shot("family", tab: 2); shot("settings", tab: 3)
    }
}

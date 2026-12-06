import XCTest

final class OnboardingUITests: XCTestCase {
    private func launch(reset: Bool, route: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-fhLang", "vi"] + (reset ? ["-fhResetOnboarding", "-fhFreshSession"] : []) + (route.map { ["-fhRoute", $0] } ?? [])
        app.launch()
        return app
    }

    func testFreshInstallWalksA01ToB01() {
        let app = launch(reset: true)
        XCTAssertTrue(app.staticTexts["Cả nhà luôn gần nhau"].waitForExistence(timeout: 5), "A02")
        XCTAssertTrue(app.progressIndicators["Bước 1 trên 3"].exists, "progress label")
        app.buttons["Tiếp tục"].tap()
        XCTAssertTrue(app.staticTexts["Một chạm là đủ"].waitForExistence(timeout: 3), "A03")
        app.buttons["Tiếp tục"].tap()
        XCTAssertTrue(app.staticTexts["Nhờ giúp khi cần"].waitForExistence(timeout: 3), "A04")
        app.buttons["Bắt đầu"].tap()
        XCTAssertTrue(app.staticTexts["Chào mừng đến Family Hug"].waitForExistence(timeout: 3), "B01")
    }

    func testSplashShowsLogoNameAndTagline() {
        let app = launch(reset: true, route: "splash")   // held on the splash so it can be seen
        let named = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Family Hug'"))
        XCTAssertTrue(named.firstMatch.waitForExistence(timeout: 5), "A01")
    }

    func testSavedFlagSkipsIntroOnRelaunch() {
        let first = launch(reset: true)
        XCTAssertTrue(first.buttons["Bỏ qua"].waitForExistence(timeout: 5))
        first.buttons["Bỏ qua"].tap()
        XCTAssertTrue(first.staticTexts["Chào mừng đến Family Hug"].waitForExistence(timeout: 3))
        first.terminate()
        let again = launch(reset: false)
        XCTAssertTrue(again.staticTexts["Chào mừng đến Family Hug"].waitForExistence(timeout: 5), "straight to B01")
        XCTAssertFalse(again.staticTexts["Cả nhà luôn gần nhau"].exists)
    }

    func testSkipFromEveryStep() {
        for step in 1...3 {
            let app = launch(reset: true)
            XCTAssertTrue(app.buttons["Bỏ qua"].waitForExistence(timeout: 5))
            for _ in 1..<step { app.buttons["Tiếp tục"].tap() }
            app.buttons["Bỏ qua"].tap()
            XCTAssertTrue(app.staticTexts["Chào mừng đến Family Hug"].waitForExistence(timeout: 3), "skip at step \(step)")
            app.terminate()
        }
    }

    func testTouchTargetsAtLeast48() {
        let app = launch(reset: true)
        XCTAssertTrue(app.buttons["Bỏ qua"].waitForExistence(timeout: 5))
        for b in [app.buttons["Bỏ qua"], app.buttons["Tiếp tục"]] {
            XCTAssertGreaterThanOrEqual(b.frame.height, 48, b.label)
            XCTAssertGreaterThanOrEqual(b.frame.width, 48, b.label)
        }
    }

    func testAccessibilityAuditOnIntro() throws {
        let app = launch(reset: true)
        XCTAssertTrue(app.buttons["Tiếp tục"].waitForExistence(timeout: 5))
        try app.performAccessibilityAudit(for: [.contrast, .elementDetection, .hitRegion, .trait]) { issue in
            // The "Bước N trên 3" progress indicator is read-only and 7 pt tall by design; the audit's hit-area rule is
            // meant for controls. Everything else (buttons, contrast, traits) must pass.
            issue.auditType == .hitRegion && (issue.element?.label.hasPrefix("Bước") ?? false)
        }
    }
}

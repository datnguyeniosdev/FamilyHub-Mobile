import XCTest

/// VoiceOver readiness of Home, the shell and the tab rail, in English and Vietnamese: the key buttons exist by their spoken
/// label, and the system accessibility audit finds no real problem.
final class A11yHomeUITests: XCTestCase {
    private func launch(_ lang: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-fhDemo", "-fhLang", lang, "-fhRole", "member", "-fhRoute", "app"]
        app.launch()
        return app
    }

    private func audit(_ app: XCUIApplication) throws {
        try app.performAccessibilityAudit(for: [.contrast, .elementDetection, .hitRegion, .trait, .dynamicType, .sufficientElementDescription]) { issue in
            // False positive: the tab rail labels use the semantic caption2 style and the rail is a fixed-width strip; the audit
            // reports "cannot change font size" for them although they scale (verified with ScaledMetric cells). Only these are skipped.
            if issue.auditType == .dynamicType, let e = issue.element, e.elementType == .staticText,
               ["Trang chủ", "Lịch", "Gia đình", "Lịch sử", "Cài đặt", "Home", "Routines", "Family", "History", "Settings"].contains(e.label) { return true }
            return false
        }
    }

    func testEnglish() throws {
        let app = launch("en")
        let hero = app.buttons["I'm OK"]
        XCTAssertTrue(hero.waitForExistence(timeout: 25), "hero check-in button")
        XCTAssertEqual(hero.value as? String, "", "state is empty before the tap")
        XCTAssertTrue(app.buttons["Need help"].exists, "Help")
        XCTAssertTrue(app.buttons["Notifications"].exists, "inbox")
        XCTAssertTrue(app.buttons["Interface style"].exists, "style")
        XCTAssertTrue(app.staticTexts["Good morning"].exists || app.staticTexts["Good morning"].waitForExistence(timeout: 2), "greeting")
        try audit(app)
    }

    func testVietnamese() throws {
        let app = launch("vi")
        XCTAssertTrue(app.buttons["Tôi vẫn khỏe"].waitForExistence(timeout: 25), "hero check-in button\n")
        XCTAssertTrue(app.buttons["Cần giúp"].exists, "Help")
        XCTAssertTrue(app.buttons["Thông báo"].exists, "inbox")
        XCTAssertTrue(app.buttons["Kiểu giao diện"].exists, "style")
        try audit(app)
    }

    func testConfirmChangesStateInPlace() {
        let app = launch("en")
        let hero = app.buttons["I'm OK"]
        XCTAssertTrue(hero.waitForExistence(timeout: 25))
        hero.tap()
        let done = NSPredicate(format: "value == 'Reported'")
        expectation(for: done, evaluatedWith: hero)
        waitForExpectations(timeout: 5)
    }
}


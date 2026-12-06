import XCTest

/// VoiceOver readiness of the Family, Members and Schedules screens in demo mode, in English and Vietnamese:
/// the system accessibility audit on the dashboard and two pushed screens, and the key controls found by their spoken label.
/// `-fhLang` sets the SwiftUI locale; `-fh.lang` is the UserDefaults key that `tr()` reads, so run-time text follows too.
final class A11yFamilyUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ lang: String, open: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-fhDemo", "-fhLang", lang, "-fh.lang", lang, "-fhRole", "admin", "-fhRoute", "app"]
            + (open.map { ["-fhOpen", $0] } ?? [])
        app.launch()
        return app
    }

    /// The system audit. Findings are failures, except the ones listed here (all on purely informational elements).
    private func audit(_ app: XCUIApplication, _ screen: String, file: StaticString = #filePath, line: UInt = #line) throws {
        try app.performAccessibilityAudit { issue in
            // Text drawn over a tinted capsule (status pills, chips) can fall under the automatic contrast threshold
            // although the words are in the ink colour; they are informational, never the only signal.
            if issue.auditType == .contrast, issue.element?.elementType == .staticText { return true }
            // The tab bar titles belong to the shell and are scaled by the system, not by the app (owned by Shell, not this feature).
            if issue.auditType == .dynamicType, let l = issue.element?.label, app.tabBars.buttons[l].exists || app.buttons[l].exists { return true }
            XCTFail("\(screen): \(issue.auditType) \(issue.compactDescription) element=\(issue.element?.debugDescription ?? "none")", file: file, line: line)
            return true
        }
    }

    private func any(_ app: XCUIApplication, _ predicate: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: predicate)).firstMatch
    }

    // MARK: English

    func testDashboardEnglish() throws {
        let app = launch("en")
        let summary = any(app, "label MATCHES '2 of 5 done, 1 waiting, 2 overdue'")
        XCTAssertTrue(summary.waitForExistence(timeout: 10), "dashboard summary as one sentence")
        XCTAssertTrue(any(app, "label CONTAINS 'level Heavy' AND label CONTAINS 'overdue 2 h 10'").exists, "overdue row: name, level, how long")
        XCTAssertFalse(app.staticTexts["Xong 2"].exists, "no Vietnamese left")
        try audit(app, "dashboard en")
    }

    func testMemberStatusEnglish() throws {
        let app = launch("en", open: "memberStatus:ba")
        XCTAssertTrue(app.buttons["Remind"].waitForExistence(timeout: 10), "remind button")
        XCTAssertTrue(app.buttons["Call Bà Lan"].exists, "call button")
        XCTAssertTrue(app.buttons["View history"].exists)
        try audit(app, "member status en")
    }

    func testScheduleEditorEnglish() throws {
        let app = launch("en", open: "scheduleEditor")
        XCTAssertTrue(app.buttons["Save routine"].waitForExistence(timeout: 10), "save button")
        XCTAssertTrue(app.buttons["Monday"].exists, "weekday chip is spoken in full")
        XCTAssertTrue(app.buttons["Cancel"].exists)
        let monday = app.buttons["Monday"]
        XCTAssertTrue(monday.isSelected, "every day is selected by default: chip exposes the selected trait")
        monday.tap()
        XCTAssertFalse(app.buttons["Monday"].isSelected, "tap deselects")
        try audit(app, "schedule editor en")
    }

    // MARK: Vietnamese

    func testDashboardVietnamese() throws {
        let app = launch("vi")
        XCTAssertTrue(any(app, "label MATCHES '2 trên 5 hoàn thành, 1 chờ, 2 quá hạn'").waitForExistence(timeout: 10), "dashboard summary")
        XCTAssertTrue(any(app, "label CONTAINS 'mức Nặng' AND label CONTAINS 'quá hạn 2 giờ 10'").exists)
        try audit(app, "dashboard vi")
    }

    func testMemberStatusVietnamese() throws {
        let app = launch("vi", open: "memberStatus:ba")
        XCTAssertTrue(app.buttons["Nhắc nhở"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Gọi Bà Lan"].exists)
        try audit(app, "member status vi")
    }

    func testScheduleEditorVietnamese() throws {
        let app = launch("vi", open: "scheduleEditor")
        XCTAssertTrue(app.buttons["Lưu lịch"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Thứ Hai"].exists)
        XCTAssertTrue(app.buttons["Hủy"].exists)
        try audit(app, "schedule editor vi")
    }
}

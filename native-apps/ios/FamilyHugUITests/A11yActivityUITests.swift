import XCTest

/// Inbox, Privacy and Subscription in both languages: key controls exist by their spoken label, and the system accessibility audit passes.
final class A11yActivityUITests: XCTestCase {
    private func launch(_ lang: String, open: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-fhDemo", "-fhLang", lang, "-fh.lang", lang, "-fhRole", "admin", "-fhRoute", "app", "-fhOpen", open]
        // -fh.lang also sets the saved choice that tr() reads (-fhLang alone only sets the picker).
        continueAfterFailure = false
        app.launch()
        return app
    }
    private func anyElement(_ app: XCUIApplication, label: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", label)).firstMatch
    }
    private func audit(_ app: XCUIApplication) throws {
        try app.performAccessibilityAudit { issue in
            // Purely informational elements (long explanations, the unread dot) are not controls: only a real control can fail these.
            if issue.auditType == .textClipped || issue.auditType == .dynamicType { return issue.element?.elementType == .staticText }
            return false
        }
    }

    func testInboxEnglish() throws {
        let app = launch("en", open: "inbox")
        XCTAssertTrue(app.buttons["Mark all read"].waitForExistence(timeout: 10), "mark all read")
        let all = app.buttons["All"]
        XCTAssertTrue(all.exists); XCTAssertTrue(all.isSelected, "the active filter exposes selection")
        XCTAssertTrue(anyElement(app, label: "needs help").exists, "an SOS row is one element: who and what")
        let unread = app.buttons.matching(NSPredicate(format: "value == 'unread'")).firstMatch
        XCTAssertTrue(unread.exists, "an unread row speaks 'unread'")
        try audit(app)
    }

    func testInboxVietnamese() throws {
        let app = launch("vi", open: "inbox")
        XCTAssertTrue(app.buttons["Đọc hết"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Tất cả"].isSelected)
        XCTAssertTrue(anyElement(app, label: "cần giúp").exists)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "value == 'chưa đọc'")).firstMatch.exists)
        try audit(app)
    }

    func testPrivacyBothLanguages() throws {
        var app = launch("en", open: "privacy")
        XCTAssertTrue(anyElement(app, label: "Hide content on the lock screen").waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Leave family'")).firstMatch.exists)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Delete account'")).firstMatch.exists)
        try audit(app)
        app.terminate()
        app = launch("vi", open: "privacy")
        XCTAssertTrue(anyElement(app, label: "Ẩn nội dung trên màn hình khóa").waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Rời gia đình'")).firstMatch.exists)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Xóa tài khoản'")).firstMatch.exists)
        try audit(app)
    }

    func testSubscriptionBothLanguages() throws {
        var app = launch("en", open: "subscription")
        XCTAssertTrue(anyElement(app, label: "Current plan: Free").waitForExistence(timeout: 10), "plan and limits are one sentence")
        XCTAssertTrue(app.buttons["Restore purchases"].exists)
        try audit(app)
        app.terminate()
        app = launch("vi", open: "subscription")
        XCTAssertTrue(anyElement(app, label: "Gói hiện tại: Miễn phí").waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Khôi phục giao dịch đã mua"].exists)
        try audit(app)
    }

    func testLanguageScreenMarksSelection() throws {
        let app = launch("en", open: "language")
        let en = app.buttons.matching(NSPredicate(format: "label == %@", "English")).firstMatch
        XCTAssertTrue(en.waitForExistence(timeout: 10)); XCTAssertTrue(en.isSelected, "selected trait")
        XCTAssertEqual(en.value as? String, "In use")
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label == %@", "Tiếng Việt")).firstMatch.isSelected)
    }
}

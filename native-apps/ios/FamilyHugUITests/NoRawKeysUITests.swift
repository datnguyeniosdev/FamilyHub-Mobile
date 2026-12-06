import XCTest

/// A raw string key (`settings_title`) must never be visible: it means a key is missing from `docs/i18n/strings.json`
/// or a screen shows a key without `tr(...)`. Visits the tabs and a set of pushed screens in both languages,
/// as admin and member, standard and senior style.
final class NoRawKeysUITests: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    private static let raw = "^[a-z0-9]+(_[a-z0-9]+)+$"
    private static let pushed = ["memberStatus:ba", "scheduleEditor", "language", "privacy", "accessibility", "contacts", "inbox", "subscription"]

    private func launch(lang: String, role: String, style: String = "standard", open: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-fhDemo", "-fhLang", lang, "-fh.lang", lang, "-fhRole", role, "-fhStyle", style, "-fhRoute", "app"]
            + (open.map { ["-fhOpen", $0] } ?? [])
        app.launch()
        return app
    }

    /// Fails for every visible static text or button whose text is a raw key.
    private func assertNoRawKeys(_ app: XCUIApplication, _ where_: String, file: StaticString = #filePath, line: UInt = #line) {
        _ = app.staticTexts.firstMatch.waitForExistence(timeout: 15)
        let p = NSPredicate(format: "label MATCHES %@ OR identifier MATCHES %@", Self.raw, Self.raw)
        for q in [app.staticTexts.matching(p), app.buttons.matching(p)] {
            for i in 0..<q.count {
                XCTFail("raw key visible on \(where_): \(q.element(boundBy: i).label)", file: file, line: line)
            }
        }
    }

    private func tabs(lang: String, role: String, style: String) {
        let app = launch(lang: lang, role: role, style: style)
        assertNoRawKeys(app, "\(lang)/\(role)/\(style) home")
        let bar = app.tabBars.firstMatch
        guard bar.waitForExistence(timeout: 3) else { return }   // senior and kids style have no tab bar
        for i in 0..<bar.buttons.count {
            bar.buttons.element(boundBy: i).tap()
            assertNoRawKeys(app, "\(lang)/\(role)/\(style) tab \(i)")
        }
    }

    func testTabsVietnameseAdminStandard() { tabs(lang: "vi", role: "admin", style: "standard") }
    func testTabsEnglishAdminStandard() { tabs(lang: "en", role: "admin", style: "standard") }
    func testTabsVietnameseMemberStandard() { tabs(lang: "vi", role: "member", style: "standard") }
    func testTabsEnglishMemberStandard() { tabs(lang: "en", role: "member", style: "standard") }
    func testHomeVietnameseAdminSenior() { tabs(lang: "vi", role: "admin", style: "senior") }
    func testHomeEnglishAdminSenior() { tabs(lang: "en", role: "admin", style: "senior") }
    func testHomeVietnameseMemberSenior() { tabs(lang: "vi", role: "member", style: "senior") }
    func testHomeEnglishMemberSenior() { tabs(lang: "en", role: "member", style: "senior") }

    func testTabsJapaneseAdminStandard() { tabs(lang: "ja", role: "admin", style: "standard") }
    func testTabsKoreanMemberStandard() { tabs(lang: "ko", role: "member", style: "standard") }
    func testPushedScreensJapaneseKorean() {   // 4 launches per language: the full list is slow
        for l in ["ja", "ko"] { for s in ["scheduleEditor", "subscription", "emergency", "profile"] { assertNoRawKeys(launch(lang: l, role: "admin", open: s), "\(l) \(s)") } }
    }

    func testPushedScreensVietnamese() {
        for s in Self.pushed { assertNoRawKeys(launch(lang: "vi", role: "admin", open: s), "vi \(s)") }
    }
    func testPushedScreensEnglish() {
        for s in Self.pushed { assertNoRawKeys(launch(lang: "en", role: "admin", open: s), "en \(s)") }
    }
    func testPushedScreensEnglishMemberSenior() {
        for s in ["profile", "language", "emergency", "sosHelper"] { assertNoRawKeys(launch(lang: "en", role: "member", style: "senior", open: s), "en member senior \(s)") }
    }
}

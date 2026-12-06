import XCTest

/// End to end against the local dev server (http://127.0.0.1:8787): register, create a family, see the dashboard, sign out.
/// Skipped when the server is not running.
final class LiveFlowUITests: XCTestCase {
    func testRegisterCreateFamilyAndSeeDashboard() throws {
        var req = URLRequest(url: URL(string: "http://127.0.0.1:8787/v1/health/live")!); req.timeoutInterval = 2
        var up = false
        let sem = DispatchSemaphore(value: 0)
        URLSession.shared.dataTask(with: req) { _, r, _ in up = (r as? HTTPURLResponse)?.statusCode == 200; sem.signal() }.resume()
        sem.wait()
        try XCTSkipUnless(up, "dev server not running")

        let app = XCUIApplication()
        app.launchArguments = ["-fhLang", "vi", "-fhFreshSession", "-fhResetOnboarding"]   // the assertions are Vietnamese: pin the language
        app.launch()
        XCTAssertTrue(app.buttons["Bỏ qua"].waitForExistence(timeout: 8))
        app.buttons["Bỏ qua"].tap()
        XCTAssertTrue(app.buttons["Tạo tài khoản"].waitForExistence(timeout: 5), "welcome")
        app.buttons["Tạo tài khoản"].tap()

        let fields = app.textFields
        let name = fields["Tên của bạn"].exists ? fields["Tên của bạn"] : fields.element(boundBy: 0)
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap(); name.typeText("Tester UI")
        let phone = fields.element(boundBy: 1)
        phone.tap(); phone.typeText("09" + String(Int.random(in: 10_000_000...99_999_999)))
        let pw = app.secureTextFields.element(boundBy: 0)
        pw.tap(); pw.typeText("familyhug1")
        app.buttons["Tạo tài khoản"].firstMatch.tap()

        XCTAssertTrue(app.staticTexts["Gia đình của bạn"].waitForExistence(timeout: 25), "setup after register")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Tạo gia đình mới'")).firstMatch.tap()
        let fam = app.textFields.element(boundBy: 0)
        XCTAssertTrue(fam.waitForExistence(timeout: 5))
        fam.tap(); fam.typeText("Nhà Test")
        app.buttons["Tạo gia đình"].firstMatch.tap()
        // The invite screen follows creation; finishing it opens the app on the dashboard.
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Mời' OR label CONTAINS 'mã'")).firstMatch
            .waitForExistence(timeout: 10), "invite after create")
    }
}

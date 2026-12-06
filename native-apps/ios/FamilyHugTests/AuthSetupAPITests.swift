import XCTest
@testable import FamilyHug

/// Auth + Setup stores against the local dev server (skipped when http://127.0.0.1:8787 is not reachable).
@MainActor
final class AuthSetupAPITests: XCTestCase {
    /// These tests assert the Vietnamese source text; tr() would follow the simulator language otherwise.
    override func setUp() { UserDefaults.standard.set("vi", forKey: "fh.lang") }
    static func phone() -> String { "09" + String(Int.random(in: 10_000_000...99_999_999)) }

    /// One signed-out device: its own client, session and stores.
    struct Device {
        let api: APIClient, session: AppSession, auth: AuthStore, setup: SetupStore
    }
    static func device() async throws -> Device {
        let api = APIClient(tokens: MemoryTokenStore())
        do { _ = try await api.get("/health/live", auth: false) }
        catch { throw XCTSkip("dev server not reachable at \(APIConfig.baseURL)") }
        let session = AppSession(defaults: UserDefaults(suiteName: "fh.test.\(UUID().uuidString)")!)
        let d = Device(api: api, session: session, auth: AuthStore(), setup: SetupStore())
        d.auth.attach(api: api, session: session); d.setup.attach(api: api, session: session)
        return d
    }

    // MARK: pure (no server)

    func testErrorCodesMapToVietnamese() {
        XCTAssertTrue(APIText.message(NetworkError()).contains("máy chủ"))
        XCTAssertEqual(APIText.message(APIError(status: 409, code: "IDENTIFIER_TAKEN")), "Tài khoản này đã tồn tại. Hãy đăng nhập.")
        XCTAssertTrue(APIText.message(APIError(status: 429, code: "RATE_LIMITED")).contains("quá nhiều"))
        XCTAssertEqual(APIText.message(APIError(status: 501, code: "NOT_CONFIGURED")), APIText.notAvailable)
        XCTAssertEqual(APIText.message(APIError(status: 401, code: "UNAUTHORIZED"), overrides: ["UNAUTHORIZED": "x"]), "x")
        XCTAssertTrue(APIText.message(APIError(status: 500, code: "WEIRD")).contains("WEIRD"))
    }

    func testServerRolesMapAndGuardianIsNeverSent() {
        XCTAssertEqual(ServerRole.userRole("organizer"), .admin)
        XCTAssertEqual(ServerRole.userRole(""), .admin)
        XCTAssertEqual(ServerRole.userRole("caregiver"), .caregiver)
        XCTAssertEqual(ServerRole.userRole("viewer"), .viewer)
        XCTAssertNil(ServerRole.wire(.guardian)); XCTAssertNil(ServerRole.wire(.member))
        XCTAssertEqual(ServerRole.wire(.admin), "organizer")
    }

    func testServerDateParsesFractionalAndPlain() {
        XCTAssertNotNil(ServerDate.parse("2026-12-13T11:10:10.1562+07:00"))
        XCTAssertNotNil(ServerDate.parse("2026-12-13T11:10:10Z"))
        XCTAssertNil(ServerDate.parse("nope"))
    }

    func testDemoStillWorksWithoutApi() async {
        let a = AuthStore(); a.seedDemo(); a.latency = .zero
        let s = AppSession(defaults: UserDefaults(suiteName: "fh.test.\(UUID().uuidString)")!)
        let ok = await a.login("ha@familyhug.vn", Demo.password, session: s)
        XCTAssertTrue(ok); XCTAssertTrue(s.signedIn)
    }

    func testUnreachableServerIsHonestOffline() async {
        let api = APIClient(base: URL(string: "http://127.0.0.1:1")!, tokens: MemoryTokenStore())
        let s = AppSession(defaults: UserDefaults(suiteName: "fh.test.\(UUID().uuidString)")!)
        let a = AuthStore(); a.attach(api: api, session: s)
        let ok = await a.login("0900000001", "familyhug1", session: s)
        XCTAssertFalse(ok); XCTAssertFalse(s.signedIn)
        XCTAssertEqual(a.error, APIText.offline)
    }

    // MARK: live

    func testRegisterDuplicateLoginWrongPasswordLogout() async throws {
        let d = try await Self.device()
        let phone = Self.phone()
        let ok = await d.auth.register(name: "Test iOS", id: phone, password: "familyhug1", session: d.session)
        XCTAssertTrue(ok)
        XCTAssertTrue(d.session.signedIn); XCTAssertFalse(d.session.hasFamily); XCTAssertEqual(d.session.displayName, "Test iOS")
        XCTAssertNotNil(d.api.tokens.access)
        XCTAssertNotEqual(d.session.userId, "me")

        await d.auth.logout(session: d.session)
        XCTAssertFalse(d.session.signedIn); XCTAssertNil(d.api.tokens.access)

        let dup = await d.auth.register(name: "Again", id: phone, password: "familyhug1", session: d.session)
        XCTAssertFalse(dup); XCTAssertEqual(d.auth.error, APIText.message(APIError(status: 409, code: "IDENTIFIER_TAKEN")))

        let bad = await d.auth.login(phone, "wrong-pass-1", session: d.session)
        XCTAssertFalse(bad); XCTAssertTrue(d.auth.error?.contains("Sai tài khoản hoặc mật khẩu") == true); XCTAssertFalse(d.session.signedIn)

        let good = await d.auth.login(phone, "familyhug1", session: d.session)
        XCTAssertTrue(good); XCTAssertTrue(d.session.signedIn)
        await d.auth.refreshMe(session: d.session)
        XCTAssertEqual(d.session.displayName, "Test iOS")
    }

    func testForgotPasswordIsNotAvailable() async throws {
        let d = try await Self.device()
        let sent = await d.auth.reset("0900000002")
        XCTAssertFalse(sent)
        XCTAssertTrue(d.auth.error?.contains("chưa khả dụng") == true)
    }

    func testCreateFamilyInviteJoinRenewRevoke() async throws {
        let a = try await Self.device(), b = try await Self.device()
        _ = await a.auth.register(name: "Chu Nha", id: Self.phone(), password: "familyhug1", session: a.session)
        let created = await a.setup.create("Nhà Test")
        XCTAssertTrue(created)
        let inv = try XCTUnwrap(a.setup.invite)
        XCTAssertEqual(inv.code.count, 8); XCTAssertNotNil(inv.id); XCTAssertNotEqual(a.session.familyId, "nguyen")
        a.setup.finish(name: "Chu Nha", style: .standard, session: a.session)
        XCTAssertTrue(a.session.hasFamily); XCTAssertEqual(a.session.role, .admin)

        // B joins by code (preview, consent = redeem, then the profile step sets the role).
        _ = await b.auth.register(name: "Co Cham", id: Self.phone(), password: "familyhug1", session: b.session)
        let found = await b.setup.lookup(inv.code.lowercased())
        XCTAssertTrue(found); XCTAssertEqual(b.setup.preview?.name, "Nhà Test")
        let joined = await b.setup.redeem(inv.code)
        XCTAssertTrue(joined)
        b.setup.finish(name: "Co Cham", style: .standard, session: b.session)
        XCTAssertEqual(b.session.role, .caregiver); XCTAssertTrue(b.session.hasFamily)

        // The used code is dead for a third person.
        let c = try await Self.device()
        _ = await c.auth.register(name: "Nguoi Ba", id: Self.phone(), password: "familyhug1", session: c.session)
        let again = await c.setup.lookup(inv.code)
        XCTAssertFalse(again); XCTAssertNotNil(c.setup.error)

        // Renew replaces the code; revoke only shows after the server accepted.
        await a.setup.renewAsync()
        let renewed = try XCTUnwrap(a.setup.invite)
        XCTAssertNotEqual(renewed.id, inv.id); XCTAssertEqual(a.setup.error, nil)
        await a.setup.revokeAsync()
        XCTAssertTrue(a.setup.invite?.revoked == true)
        let afterRevoke = await c.setup.lookup(renewed.code)
        XCTAssertFalse(afterRevoke)
    }

    func testWrongInviteCodeGivesMessage() async throws {
        let d = try await Self.device()
        _ = await d.auth.register(name: "X Y", id: Self.phone(), password: "familyhug1", session: d.session)
        let ok = await d.setup.lookup("ZZZZZZZZ")
        XCTAssertFalse(ok); XCTAssertTrue(d.setup.error?.contains("không đúng") == true)
    }
}

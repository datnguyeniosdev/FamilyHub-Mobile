import XCTest
@testable import FamilyHug

final class SettingsAPITests: XCTestCase {
    func testPrefsRequestShape() async throws {
        let api = StubURLProtocol.client()
        StubURLProtocol.handler = { req in (200, ["success_notifications": req.httpMethod == "PATCH"]) }
        let s = SettingsAPI(api: api)
        let off = try await s.successNotifications()
        XCTAssertFalse(off)
        let on = try await s.setSuccessNotifications(true)
        XCTAssertTrue(on)
        XCTAssertEqual(StubURLProtocol.seen[1].httpMethod, "PATCH")
        XCTAssertEqual((try JSONSerialization.jsonObject(with: StubURLProtocol.seen[1].bodyData) as! JSON)["success_notifications"] as? Bool, true)
    }

    func testStoreChangesPrefOnlyAfterServerAccepted() async throws {
        let api = StubURLProtocol.client()
        let st = await SettingsStore(defaults: UserDefaults(suiteName: "t-" + UUID().uuidString)!)
        await st.attach(api: api)
        StubURLProtocol.handler = { _ in StubURLProtocol.error("FORBIDDEN", 403) }
        let err = await st.setConfirmations(true)
        XCTAssertNotNil(err)
        let c1 = await st.prefs.confirmations
        XCTAssertFalse(c1)                                        // unchanged: the server said no
        StubURLProtocol.handler = { _ in (200, ["success_notifications": true]) }
        let ok = await st.setConfirmations(true)
        XCTAssertNil(ok)
        let c2 = await st.prefs.confirmations
        XCTAssertTrue(c2)
    }

    func testDemoStoreStillWorksWithoutServer() async throws {
        let st = await SettingsStore(defaults: UserDefaults(suiteName: "t-" + UUID().uuidString)!)
        let e = await st.setConfirmations(true)
        XCTAssertNil(e)
        let c = await st.prefs.confirmations
        XCTAssertTrue(c)
        let live = await st.isLive
        XCTAssertFalse(live)
    }

    func testPushTokenAndDeleteRequests() async throws {
        let api = StubURLProtocol.client()
        StubURLProtocol.handler = { _ in (204, nil) }
        let s = SettingsAPI(api: api)
        try await s.registerPushToken("abc")
        try await s.deleteAccount(password: "pw")
        XCTAssertEqual(StubURLProtocol.seen.map { "\($0.httpMethod!) \($0.url!.path)" }, ["POST /v1/devices/push-token", "DELETE /v1/me"])
        XCTAssertNil(api.tokens.access)                           // signed out locally after the server accepted
    }

    func testLivePrefsExportPushAndDelete() async throws {
        let a = try await CheckInLive.adult()
        let s = SettingsAPI(api: a.api)
        let before = try await s.successNotifications()
        XCTAssertFalse(before)
        try await s.setSuccessNotifications(true)
        let after = try await s.successNotifications()
        XCTAssertTrue(after)
        let json = try await s.exportData()
        XCTAssertTrue(json.contains(a.phone) || json.contains("Live Adult"))
        try await s.registerPushToken("fh-test-" + UUID().uuidString)

        do { try await s.deleteAccount(password: "wrong-pass-1"); XCTFail("wrong password must fail") }
        catch let e as APIError { XCTAssertTrue([400, 401, 403].contains(e.status)) }
        XCTAssertNotNil(a.api.tokens.access)                      // a failed delete keeps the session
        try await s.deleteAccount(password: "familyhug1")
        XCTAssertNil(a.api.tokens.access)
        let c = APIClient(tokens: MemoryTokenStore())
        do { _ = try await c.post("/auth/login", body: ["identifier": a.phone, "password": "familyhug1"], auth: false); XCTFail("deleted account must not sign in") }
        catch is APIError {}
    }
}

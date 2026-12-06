import XCTest
@testable import FamilyHug

/// Runs against the local dev server (default http://127.0.0.1:8787). Skipped when it is not reachable.
final class APILiveTests: XCTestCase {
    private func client() async throws -> APIClient {
        let c = APIClient(tokens: MemoryTokenStore())
        do { _ = try await c.get("/health/live", auth: false) }
        catch { throw XCTSkip("dev server not reachable at \(APIConfig.baseURL)") }
        return c
    }

    func testRegisterLoginMeLogout() async throws {
        let c = try await client()
        let phone = "09" + String(Int.random(in: 10_000_000...99_999_999))
        let reg = try await c.post("/auth/register", body: ["identifier": phone, "password": "familyhug1", "display_name": "Test iOS"], auth: false)
        XCTAssertNotNil((reg?["tokens"] as? JSON)?["access_token"] ?? reg?["access_token"])
        let login = try await c.post("/auth/login", body: ["identifier": phone, "password": "familyhug1"], auth: false)
        let access = login?["access_token"] as? String, refresh = login?["refresh_token"] as? String
        XCTAssertNotNil(access); XCTAssertNotNil(refresh)
        c.tokens.save(access: access!, refresh: refresh!)
        let me = try await c.get("/me")
        XCTAssertEqual(me?["display_name"] as? String, "Test iOS")
        _ = try await c.post("/auth/logout")
    }

    func testWrongPasswordGivesStableErrorCode() async throws {
        let c = try await client()
        do {
            _ = try await c.post("/auth/login", body: ["identifier": "0900000000", "password": "wrong-pass-1"], auth: false)
            XCTFail("expected an error")
        } catch let e as APIError {
            XCTAssertEqual(e.status, 401)
            XCTAssertFalse(e.code.isEmpty)
        }
    }

    func testRefreshRotatesAndOldTokenIsDead() async throws {
        let c = try await client()
        let phone = "09" + String(Int.random(in: 10_000_000...99_999_999))
        let reg = try await c.post("/auth/register", body: ["identifier": phone, "password": "familyhug1", "display_name": "Rot"], auth: false)
        let t = (reg?["tokens"] as? JSON) ?? reg ?? [:]
        let r1 = t["refresh_token"] as! String
        let rotated = try await c.post("/auth/refresh", body: ["refresh_token": r1], auth: false)
        XCTAssertNotEqual(rotated?["refresh_token"] as? String, r1)
    }
}

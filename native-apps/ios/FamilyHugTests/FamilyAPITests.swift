import XCTest
@testable import FamilyHug

/// Shared by the three API test files: a fresh account with one family and one member on the dev server.
/// Skipped when http://127.0.0.1:8787/v1/health/live is not reachable.
enum LiveFixture {
    struct Ctx { let api: APIClient; let familyId: String; let memberId: String }

    static func make() async throws -> Ctx {
        let c = APIClient(tokens: MemoryTokenStore())
        do { _ = try await c.get("/health/live", auth: false) } catch { throw XCTSkip("dev server not reachable at \(APIConfig.baseURL)") }
        let phone = "09" + String(Int.random(in: 10_000_000...99_999_999))
        let reg = try await c.post("/auth/register", body: ["identifier": phone, "password": "familyhug1", "display_name": "Test iOS"], auth: false)
        let t = (reg?["tokens"] as? JSON) ?? reg ?? [:]
        c.tokens.save(access: t["access_token"] as! String, refresh: t["refresh_token"] as! String)
        let fam = try await c.post("/families", body: ["name": "Gia đình thử"])
        let fid = fam!["id"] as! String
        let m = try await c.post("/families/\(fid)/members", body: ["display_name": "Bà Lan", "phone": "0901234567"])
        return Ctx(api: c, familyId: fid, memberId: m!["id"] as! String)
    }

    /// A client that can never connect: for the honest-offline paths.
    static func unreachable() -> APIClient {
        let t = MemoryTokenStore(); t.save(access: "a", refresh: "r")
        return APIClient(base: URL(string: "http://127.0.0.1:1")!, tokens: t)
    }
}

@MainActor
final class FamilyAPITests: XCTestCase {
    /// These tests assert the Vietnamese source text; tr() would follow the simulator language otherwise.
    override func setUp() { UserDefaults.standard.set("vi", forKey: "fh.lang") }
    private let now = SrvDate.parse("2026-12-06T10:00:00+07:00")!

    func testServerDatesWithAndWithoutFractions() {
        XCTAssertNotNil(SrvDate.parse("2026-12-06T16:00:00+07:00"))
        XCTAssertNotNil(SrvDate.parse("2026-12-06T09:00:00.123Z"))
        XCTAssertNil(SrvDate.parse("nope"))
        XCTAssertEqual(SrvDate.parse(SrvDate.string(now)), now)
    }

    func testErrorsMapToHonestStates() {
        XCTAssertEqual(SrvState(NetworkError()), .offline)
        XCTAssertEqual(SrvState(APIError(status: 403, code: "FORBIDDEN")), .failed("FORBIDDEN"))
        XCTAssertNotNil(SrvState.offline.message)
        XCTAssertNil(SrvState.ready.message)
    }

    func testOverdueMemberMapping() {
        let m = FamilyOverviewAPI.member([
            "member_id": "m1", "display_name": "Bé Bin", "phone": "0901", "last_checkin_at": NSNull(),
            "overdue": [["type": "arrived_school", "title": NSNull(), "scheduled_at": "2026-12-06T07:30:00+07:00", "due_at": "2026-12-06T08:00:00+07:00"]],
            "next": NSNull(),
        ], now: now)
        XCTAssertEqual(m.status, .overdue)
        XCTAssertEqual(m.overdueMinutes, 120)
        XCTAssertEqual(m.question, CheckKind.school.question)
        XCTAssertEqual(m.phone, "0901")
    }

    func testPendingConfirmedAndEmptyMapping() {
        let pending = FamilyOverviewAPI.member(["member_id": "a", "display_name": "A", "last_checkin_at": NSNull(), "overdue": [],
            "next": ["type": "medication", "title": "Uống thuốc huyết áp", "state": "pending", "scheduled_at": "2026-12-06T12:00:00+07:00"]], now: now)
        XCTAssertEqual(pending.status, .pending)
        XCTAssertEqual(pending.question, "Uống thuốc huyết áp")
        let done = FamilyOverviewAPI.member(["member_id": "b", "display_name": "B", "last_checkin_at": "2026-12-06T08:05:00+07:00", "overdue": [],
            "next": ["type": "daily_checkin", "state": "scheduled", "scheduled_at": "2026-12-07T08:00:00+07:00"]], now: now)
        XCTAssertEqual(done.status, .confirmed)
        let none = FamilyOverviewAPI.member(["member_id": "c", "display_name": "C", "last_checkin_at": NSNull(), "overdue": [], "next": NSNull()], now: now)
        XCTAssertEqual(none.status, .pending)
        XCTAssertEqual(none.timeLabel, "--:--")
    }

    func testUnreachableServerShowsOfflineNotDemoData() async {
        let s = FamilyStore()
        s.attach(api: LiveFixture.unreachable(), live: true)
        await s.load("nguyen")
        XCTAssertEqual(s.loadState, .offline)
        XCTAssertTrue(s.overview("nguyen").members.isEmpty)   // never the demo family
        XCTAssertTrue(s.families.isEmpty)
    }

    func testDemoModeUnchangedWithoutAttach() async {
        let s = FamilyStore(demo: true)
        s.attach(api: LiveFixture.unreachable(), live: false)
        XCTAssertFalse(s.isLive)
        XCTAssertEqual(s.overview("nguyen").total, 5)
    }

    func testLiveOverviewAndFamilies() async throws {
        let c = try await LiveFixture.make()
        let s = FamilyStore()
        s.attach(api: c.api, live: true)
        await s.load("nguyen")                      // a demo slug means "my first family"
        XCTAssertEqual(s.loadState, .ready)
        let o = s.overview("nguyen")
        XCTAssertEqual(o.id, c.familyId)
        XCTAssertEqual(o.name, "Gia đình thử")
        XCTAssertEqual(o.members.map(\.name), ["Bà Lan"])
        XCTAssertEqual(o.members.first?.phone, "0901234567")
        await s.loadFamilies()
        XCTAssertEqual(s.families.map(\.id), [c.familyId])
        XCTAssertEqual(s.families.first?.memberCount, 1)
        XCTAssertEqual(s.families.first?.roleLabel, "Chủ nhóm")
    }
}

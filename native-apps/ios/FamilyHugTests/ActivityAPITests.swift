import XCTest
@testable import FamilyHug

@MainActor
final class ActivityAPITests: XCTestCase {
    func testEventMapping() {
        let api = ActivityAPI(api: LiveFixture.unreachable())
        let e = api.event(["id": "sos:abc", "kind": "sosSent", "member_id": "m1", "at": "2026-12-06T08:00:00+07:00", "read": false,
                           "ref_id": "abc", "note": NSNull(),
                           "acks": [["account_id": "acc1", "at": "2026-12-06T08:01:00+07:00"]]], "f")!
        XCTAssertEqual(e.kind, .sosSent); XCTAssertEqual(e.refId, "abc"); XCTAssertFalse(e.read)
        XCTAssertEqual(e.acks, [Ack(memberId: "acc1", at: SrvDate.parse("2026-12-06T08:01:00+07:00")!)])
        XCTAssertEqual(e.at, SrvDate.parse("2026-12-06T08:00:00+07:00"))      // server time, not the phone's
        let odd = api.event(["id": "x", "kind": "somethingNew", "member_id": "m", "at": "2026-12-06T08:00:00Z", "read": true, "acks": []], "f")!
        XCTAssertEqual(odd.kind, .confirmed)                                   // unknown kinds fall back like Flutter
        XCTAssertNil(api.event(["id": "x", "kind": "joined", "member_id": "m", "at": "bad"], "f"))
    }

    func testUnreachableShowsOfflineNotDemoEvents() async {
        let a = ActivityStore(seed: true)
        XCTAssertFalse(a.events.isEmpty)                       // demo fixtures, only when asked for
        a.attach(api: LiveFixture.unreachable(), live: true)
        XCTAssertTrue(a.events.isEmpty)
        await a.load("nguyen")
        XCTAssertEqual(a.loadState, .offline)
        XCTAssertTrue(a.events.isEmpty)
        await a.loadNotifications()
        XCTAssertEqual(a.notificationsState, .offline)
    }

    func testLiveSosAndHelperNeverFakeSuccess() async {
        let a = ActivityStore()
        a.attach(api: LiveFixture.unreachable(), live: true)
        await a.sendSos(familyId: "nguyen", me: "me")
        XCTAssertEqual(a.sosState, .failed)
        await a.remind("m", familyId: "nguyen")                 // not loaded, offline: failed, not "sent"
        XCTAssertEqual(a.reminder("m"), .failed)
    }

    func testLiveFeedReadMarksAndNotifications() async throws {
        let c = try await LiveFixture.make()
        let a = ActivityStore(); a.attach(api: c.api, live: true)
        await a.load("nguyen")
        XCTAssertEqual(a.loadState, .ready)
        XCTAssertTrue(a.events.isEmpty)
        XCTAssertEqual(a.name(c.memberId, me: "x"), "Bà Lan")
        XCTAssertEqual(a.phone(c.memberId), "0901234567")
        await a.loadNotifications()
        XCTAssertEqual(a.notificationsState, .ready)
        XCTAssertEqual(a.unreadNotifications, 0)
        await a.liveMarkAllRead(familyId: "nguyen", userId: "x", role: .admin)
        XCTAssertEqual(a.actionState, .ready)
        await a.liveMarkRead(["not-an-event"])                  // unknown ids are ignored, no server call
        XCTAssertEqual(a.actionState, .ready)
    }

    func testLiveServerContractReadsAndErrors() async throws {
        let c = try await LiveFixture.make()
        let api = ActivityAPI(api: c.api)
        let evs = try await api.events(fid: c.familyId)
        XCTAssertTrue(evs.isEmpty)
        try await api.markRead(fid: c.familyId, ids: ["anything"])              // 204
        try await api.markAllNotificationsRead()                                // 204
        let r = try await api.notifications()
        XCTAssertNil(r.next)
        do { try await api.acknowledge(eventId: "sos:\(UUID().uuidString.lowercased())"); XCTFail("expected an error") }
        catch let e as APIError { XCTAssertTrue([403, 404].contains(e.status), "got \(e)") }
        do { _ = try await api.events(fid: UUID().uuidString.lowercased()); XCTFail("expected an error") }
        catch let e as APIError { XCTAssertTrue([403, 404].contains(e.status)) }
    }
}

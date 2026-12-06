import XCTest
@testable import FamilyHug

@MainActor
final class SchedulesAPITests: XCTestCase {
    /// These tests assert the Vietnamese source text; tr() would follow the simulator language otherwise.
    override func setUp() { UserDefaults.standard.set("vi", forKey: "fh.lang") }
    private let utc = TimeZone(identifier: "UTC")!
    private let hcm = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
    func testKindMappingRoundTrips() {
        for k in CheckKind.allCases { XCTAssertEqual(CheckKind(serverType: k.serverType), k) }
        XCTAssertEqual(CheckKind(serverType: "good_morning"), .health)
        XCTAssertEqual(CheckKind(serverType: "water"), .custom)
    }

    func testRoutineJsonToSchedule() {
        let api = SchedulesAPI(api: LiveFixture.unreachable(), zone: utc)   // no `timezone` on a routine = UTC
        let s = api.schedule(["id": "r1", "family_id": "f", "member_id": "m", "type": "medication", "title": NSNull(), "local_time": "07:30",
                              "repeat_days": [1, 2, 3], "grace_minutes": 60, "enabled": true, "paused": false, "paused_until": NSNull()])!
        XCTAssertEqual(s.minutes, 450); XCTAssertEqual(s.kind, .medicine); XCTAssertEqual(s.weekdays, [1, 2, 3])
        XCTAssertEqual(s.rules.overdueAfterMin, 60); XCTAssertTrue(s.active); XCTAssertNil(s.pausedUntil)
        // Paused until 10 Dec 00:00 (exclusive end) = paused through 9 Dec.
        let p = api.schedule(["id": "r2", "member_id": "m", "type": "custom", "title": "Đã ăn sáng chưa?", "local_time": "08:00",
                              "repeat_days": [7], "grace_minutes": 30, "enabled": true, "paused": true, "paused_until": "2026-12-10T00:00:00+00:00"])!
        let end = SrvDate.parse("2026-12-10T00:00:00+00:00")!
        XCTAssertEqual(p.pausedUntil, Calendar.current.date(byAdding: .day, value: -1, to: Calendar.current.startOfDay(for: end)))
        XCTAssertEqual(p.question, "Đã ăn sáng chưa?")
        // Open-ended pause shows as stopped.
        let o = api.schedule(["id": "r3", "member_id": "m", "type": "meal", "local_time": "12:00", "repeat_days": [1], "grace_minutes": 30,
                              "enabled": true, "paused": true, "paused_until": NSNull()])!
        XCTAssertFalse(o.active)
    }

    func testRequestBody() {
        var d = ScheduleDraft(); d.kind = .custom; d.customQuestion = "  Ăn chưa?  "; d.minutes = 485; d.weekdays = [3, 1]; d.rules.overdueAfterMin = 15
        let b = SchedulesAPI.body(d, zone: utc)
        XCTAssertEqual(b["local_time"] as? String, "08:05"); XCTAssertEqual(b["repeat_days"] as? [Int], [1, 3])
        XCTAssertEqual(b["grace_minutes"] as? Int, 15); XCTAssertEqual(b["title"] as? String, "Ăn chưa?")
    }

    func testRequestBodyIsSavedInUTCWithTheDayShifted() {
        var d = ScheduleDraft(); d.minutes = 60; d.weekdays = [1]; d.kind = .health          // 01:00 Monday in Vietnam
        let b = SchedulesAPI.body(d, zone: hcm)
        XCTAssertEqual(b["local_time"] as? String, "18:00"); XCTAssertEqual(b["timezone"] as? String, "UTC")
        XCTAssertEqual(b["repeat_days"] as? [Int], [7])                                      // 18:00 Sunday UTC
    }

    func testRoutineIsShownInTheDeviceZone() {
        let r: JSON = ["id": "r", "member_id": "m", "type": "daily_checkin", "local_time": "03:00", "timezone": "UTC", "repeat_days": [7],
                       "grace_minutes": 30, "enabled": true, "paused": false]
        let s = SchedulesAPI(api: LiveFixture.unreachable(), zone: hcm).schedule(r)!
        XCTAssertEqual(s.minutes, 600); XCTAssertEqual(s.weekdays, [7])                      // 10:00 Sunday in Vietnam
        var legacy = r; legacy["timezone"] = "Asia/Tokyo"; legacy["local_time"] = "08:00"    // saved in another zone
        XCTAssertEqual(SchedulesAPI(api: LiveFixture.unreachable(), zone: hcm).schedule(legacy)!.minutes, 6 * 60)
    }

    /// Real server: a routine created at 10:00 (device zone) is stored as UTC, and reads back as 10:00 in the device zone.
    func testLiveRoutineIsStoredInUTCAndReadBackInTheDeviceZone() async throws {
        let c = try await LiveFixture.make()
        for zone in [hcm, TimeZone(identifier: "America/Los_Angeles")!, TimeZone.current] {
            let api = SchedulesAPI(api: c.api, zone: zone)
            var d = ScheduleDraft(); d.memberIds = [c.memberId]; d.kind = .health; d.minutes = 10 * 60; d.weekdays = [1, 3]
            let saved = try await api.save(d, selected: c.familyId)[0]
            XCTAssertEqual(saved.minutes, 600); XCTAssertEqual(saved.weekdays, [1, 3])        // reads back as 10:00 Mon, Wed
            let raw = try await c.api.get("/routines/\(saved.id)")                           // what the server stored
            let utc = ScheduleTimeZone.toUTC(.init(minutes: 600, weekdays: [1, 3]), from: zone)
            XCTAssertEqual(raw?["timezone"] as? String, "UTC")
            XCTAssertEqual(raw?["local_time"] as? String, ScheduleRules.hm(utc.minutes))
            XCTAssertEqual(Set(raw?["repeat_days"] as? [Int] ?? []), utc.weekdays)
            try await api.delete(saved.id)
        }
        // A 10:00 routine in Vietnam is 03:00 UTC on the server.
        let vn = SchedulesAPI(api: c.api, zone: hcm)
        var d = ScheduleDraft(); d.memberIds = [c.memberId]; d.kind = .health; d.minutes = 600; d.weekdays = [1, 2, 3, 4, 5, 6, 7]
        let s = try await vn.save(d, selected: c.familyId)[0]
        let stored = try await c.api.get("/routines/\(s.id)")
        XCTAssertEqual(stored?["local_time"] as? String, "03:00")
    }

    func testOfflineActionsChangeNothingAndSayWhy() async {
        let store = SchedulesStore()
        store.attach(api: LiveFixture.unreachable(), live: true)
        XCTAssertTrue(store.items.isEmpty)                    // no demo routines in live mode
        await store.load("nguyen")
        XCTAssertEqual(store.loadState, .offline)
        var d = ScheduleDraft(); d.memberIds = ["m"]
        let ok = await store.submit(d, familyId: "nguyen")
        XCTAssertFalse(ok)
        XCTAssertTrue(store.items.isEmpty)
        XCTAssertNotNil(store.saveError)
        let gone = await store.delete("x")                    // offline must not claim success
        XCTAssertFalse(gone)
        XCTAssertNotNil(store.notice)
    }

    func testBookedAheadPauseAndSkipAreNotFaked() {
        let store = SchedulesStore()
        store.attach(api: LiveFixture.unreachable(), live: true)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 3, to: Date())!
        store.pauseRange("x", from: tomorrow, to: tomorrow)
        XCTAssertTrue(store.notice?.text.contains("chưa hỗ trợ") == true)
        store.notice = nil
        store.skipNext("x")
        XCTAssertTrue(store.notice?.text.contains("chưa hỗ trợ") == true)
    }

    func testLiveRoutineLifecycle() async throws {
        let c = try await LiveFixture.make()
        let store = SchedulesStore()
        store.attach(api: c.api, live: true)
        await store.load("nguyen")
        XCTAssertEqual(store.loadState, .ready)
        XCTAssertTrue(store.items.isEmpty)
        XCTAssertEqual(store.choices(familyId: "nguyen").map(\.name), ["Bà Lan"])

        // Create
        var d = ScheduleDraft(); d.memberIds = [c.memberId]; d.kind = .medicine; d.minutes = 480; d.weekdays = ScheduleRules.weekdaysOnly
        var ok = await store.submit(d, familyId: "nguyen")
        XCTAssertTrue(ok)
        let s = try XCTUnwrap(store.items.first)
        XCTAssertEqual(store.items.count, 1)
        XCTAssertEqual(s.kind, .medicine); XCTAssertEqual(s.minutes, 480); XCTAssertEqual(s.weekdays, ScheduleRules.weekdaysOnly)
        XCTAssertEqual(store.names(s.memberIds), "Bà Lan")
        XCTAssertEqual(store.notice?.text, "Đã tạo lịch")

        // Edit time, grace; type stays (the server does not change it)
        var e = ScheduleDraft(s); e.minutes = 545; e.rules.overdueAfterMin = 60
        ok = await store.submit(e, familyId: "nguyen")
        XCTAssertTrue(ok)
        XCTAssertEqual(store.byId(s.id)?.minutes, 545); XCTAssertEqual(store.byId(s.id)?.rules.overdueAfterMin, 60)

        // Pause 3 days in place, then resume
        await store.livePause(s.id, through: Calendar.current.date(byAdding: .day, value: 2, to: Calendar.current.startOfDay(for: Date()))!)
        XCTAssertTrue(store.byId(s.id)!.isPaused(Date()))
        XCTAssertNotNil(store.byId(s.id)?.pausedUntil)
        await store.liveSetActive(s.id, true)
        XCTAssertFalse(store.byId(s.id)!.isPaused(Date()))
        // Stop, then resume
        await store.liveSetActive(s.id, false)
        XCTAssertEqual(store.byId(s.id)?.active, false)
        await store.liveSetActive(s.id, true)
        XCTAssertEqual(store.byId(s.id)?.active, true)
        XCTAssertTrue(store.busy.isEmpty)

        // Occurrences and templates
        let api = SchedulesAPI(api: c.api)
        let occ = try await api.occurrences(s.id)
        XCTAssertTrue(occ.allSatisfy { $0.routineId == s.id })
        let t = try await api.templates()
        XCTAssertTrue(t.contains { $0.type == "medication" && $0.defaultTime == "08:00" })

        // A fresh store sees the same routine from the server
        let again = SchedulesStore(); again.attach(api: c.api, live: true)
        await again.load(c.familyId)
        XCTAssertEqual(again.items.map(\.id), [s.id])

        // Delete (live: really gone, no fake undo); deleting again still counts as gone
        let gone = await store.delete(s.id)
        XCTAssertTrue(gone)
        XCTAssertTrue(store.items.isEmpty)
        XCTAssertNil(store.notice?.undo)
        await again.load(c.familyId)
        XCTAssertTrue(again.items.isEmpty)
    }

    func testOneRoutinePerPersonOnCreate() async throws {
        let c = try await LiveFixture.make()
        let m2 = try await c.api.post("/families/\(c.familyId)/members", body: ["display_name": "Ông Hải"])
        let store = SchedulesStore(); store.attach(api: c.api, live: true)
        var d = ScheduleDraft(); d.memberIds = [c.memberId, m2!["id"] as! String]; d.kind = .health
        let ok = await store.submit(d, familyId: c.familyId)
        XCTAssertTrue(ok)
        XCTAssertEqual(store.items.count, 2)
        XCTAssertEqual(Set(store.items.flatMap(\.memberIds)).count, 2)
    }
}

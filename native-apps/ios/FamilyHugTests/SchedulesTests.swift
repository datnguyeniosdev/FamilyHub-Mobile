import XCTest
@testable import FamilyHug

@MainActor
final class SchedulesTests: XCTestCase {
    /// These tests assert the Vietnamese source text; tr() would follow the simulator language otherwise.
    override func setUp() { UserDefaults.standard.set("vi", forKey: "fh.lang") }
    private var cal: Calendar { .current }
    private func date(_ y: Int, _ m: Int, _ d: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: d))! }

    func testHmPadsAndDaysLabels() {
        XCTAssertEqual(ScheduleRules.hm(450), "07:30")
        XCTAssertEqual(ScheduleRules.hm(0), "00:00")
        XCTAssertEqual(ScheduleRules.days(ScheduleRules.everyDay), "Mỗi ngày")
        XCTAssertEqual(ScheduleRules.days(ScheduleRules.weekdaysOnly), "Thứ 2 - Thứ 6")
        XCTAssertEqual(ScheduleRules.days([7, 1, 3]), "T2, T4, CN")
    }

    func testValidationMessages() {
        XCTAssertEqual(ScheduleRules.members([]), "Chọn ít nhất một người")
        XCTAssertNil(ScheduleRules.members(["ba"]))
        XCTAssertNotNil(ScheduleRules.question(.custom, " ab "))
        XCTAssertNil(ScheduleRules.question(.custom, "abc"))
        XCTAssertNil(ScheduleRules.question(.health, ""))
        XCTAssertEqual(ScheduleRules.weekdays([]), "Chọn ít nhất một ngày")
    }

    func testWeekend() {
        let (a, b) = ScheduleRules.weekend(date(2026, 12, 9))   // Wednesday
        XCTAssertEqual(a, date(2026, 12, 12)); XCTAssertEqual(b, date(2026, 12, 13))
        let (c, d) = ScheduleRules.weekend(date(2026, 12, 13))  // Sunday: just today
        XCTAssertEqual(c, date(2026, 12, 13)); XCTAssertEqual(d, c)
        XCTAssertEqual(ScheduleRules.weekend(date(2026, 12, 12)).0, date(2026, 12, 12))  // Saturday
    }

    func testSummerBreak() {
        XCTAssertEqual(ScheduleRules.summerBreak(date(2026, 7, 1)).0, date(2026, 6, 1))
        XCTAssertEqual(ScheduleRules.summerBreak(date(2026, 8, 31)).1, date(2026, 8, 31))
        XCTAssertEqual(ScheduleRules.summerBreak(date(2026, 9, 1)).0, date(2027, 6, 1))
    }

    func testPauseIdempotentAndResumeClearsAll() {
        let store = SchedulesStore(items: SchedulesStore.demo)
        store.setActive("s1", false); store.setActive("s1", false)
        XCTAssertFalse(store.byId("s1")!.active)
        store.skipNext("s1"); store.pauseDays("s1", 3)
        store.setActive("s1", true); store.setActive("s1", true)
        let s = store.byId("s1")!
        XCTAssertTrue(s.active); XCTAssertNil(s.pausedUntil); XCTAssertNil(s.pausedFrom); XCTAssertFalse(s.skipNext)
        XCTAssertEqual(store.items.count, 5)
    }

    func testPauseDaysAndLabels() {
        let store = SchedulesStore(items: SchedulesStore.demo)
        let now = date(2026, 12, 6)
        store.now = { now }
        store.pauseDays("s2", 1)
        XCTAssertEqual(store.byId("s2")!.pauseLabel(now), "Tạm dừng hôm nay")
        XCTAssertTrue(store.byId("s2")!.isPaused(now))
        XCTAssertFalse(store.byId("s2")!.isPaused(date(2026, 12, 7)))
        store.pauseDays("s3", 7)
        XCTAssertEqual(store.byId("s3")!.pauseLabel(now), "Tạm dừng đến 12/12")
        store.pauseRange("s4", from: date(2026, 12, 20), to: date(2026, 12, 22))
        XCTAssertEqual(store.byId("s4")!.pauseLabel(now), "Tạm dừng từ 20/12 đến 22/12")
        XCTAssertFalse(store.byId("s4")!.isPaused(now), "booked ahead is not paused yet")
        store.skipNext("s1")
        XCTAssertEqual(store.byId("s1")!.pauseLabel(now), "Bỏ qua lần tới")
        XCTAssertFalse(store.byId("s1")!.isPaused(now))
    }

    func testFilter() {
        let store = SchedulesStore(items: SchedulesStore.demo)
        store.now = { self.date(2026, 12, 6) }
        store.setActive("s1", false)
        store.filter = .paused
        XCTAssertEqual(store.filtered(familyId: "nguyen").map(\.id), ["s1"])
        store.filter = .active
        XCTAssertEqual(store.filtered(familyId: "nguyen").count, 4)
        XCTAssertTrue(store.filtered(familyId: "ngoai").isEmpty)
    }

    func testDraftDirtyTracking() {
        let s = SchedulesStore.demo[0]
        var d = ScheduleDraft(s)
        let initial = d
        XCTAssertTrue(d.sameAs(initial))
        d.minutes += 5; XCTAssertFalse(d.sameAs(initial))
        d.minutes = s.minutes; XCTAssertTrue(d.sameAs(initial))
        d.toggleDay(3); XCTAssertFalse(d.sameAs(initial))
        d.toggleDay(3); XCTAssertTrue(d.sameAs(initial))
        d.toggleMember("kid"); d.toggleMember("kid"); XCTAssertTrue(d.sameAs(initial))
        d.rules.notifyAdmins.toggle(); XCTAssertFalse(d.sameAs(initial))
        d.rules.notifyAdmins.toggle()
        d.customQuestion = "  "; XCTAssertTrue(d.sameAs(initial), "whitespace only is not a change")
    }

    func testDraftErrorOrder() {
        var d = ScheduleDraft()
        XCTAssertEqual(d.error, "Chọn ít nhất một người")
        d.toggleMember("ba"); XCTAssertNil(d.error)
        d.kind = .custom; XCTAssertEqual(d.error, "Nhập câu hỏi (ít nhất 3 ký tự)")
        d.customQuestion = "Ăn sáng chưa?"; d.weekdays = []
        XCTAssertEqual(d.error, "Chọn ít nhất một ngày")
    }

    func testSaveCreateEditKeepsPauseAndRejectsInvalid() {
        let store = SchedulesStore(items: SchedulesStore.demo)
        XCTAssertNil(store.save(ScheduleDraft(), familyId: "nguyen"))
        var d = ScheduleDraft(); d.toggleMember("me")
        let created = store.save(d, familyId: "nguyen")!
        XCTAssertEqual(store.items.count, 6)
        XCTAssertEqual(store.notice?.text, "Đã tạo lịch")
        store.pauseDays(created.id, 2)
        var e = ScheduleDraft(store.byId(created.id)!); e.minutes = 600
        store.save(e, familyId: "nguyen")
        XCTAssertEqual(store.items.count, 6)
        XCTAssertEqual(store.byId(created.id)!.minutes, 600)
        XCTAssertNotNil(store.byId(created.id)!.pausedUntil)
    }

    func testDeleteAndUndo() {
        let store = SchedulesStore(items: SchedulesStore.demo)
        store.selectedId = "s1"
        let removed = store.remove("s1")!
        XCTAssertNil(store.byId("s1")); XCTAssertNil(store.selectedId)
        XCTAssertEqual(store.notice?.undo?.id, "s1")
        store.restore(removed); store.restore(removed)
        XCTAssertEqual(store.items.filter { $0.id == "s1" }.count, 1)
        XCTAssertNil(store.notice)
    }
}

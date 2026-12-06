import XCTest
import ActivityKit
@testable import FamilyHug

/// Pure parts of the widgets and Live Activities. A unit test CANNOT start a real Live Activity (needs the app in the foreground
/// on a device or simulator with the feature on): that is checked by hand from the Debug panel.
@MainActor
final class WidgetStateTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    // MARK: state mapping

    func testHeroStateToWidgetState() {
        let s = WidgetPublisher.stateString
        XCTAssertEqual(s(.pending), "pending")
        XCTAssertEqual(s(.submitting), "queued", "a widget cannot show sending: it is waiting, never confirmed")
        XCTAssertEqual(s(.queued), "queued")
        XCTAssertEqual(s(.confirmed(t0)), "confirmed")
        XCTAssertEqual(s(.alreadyConfirmed(t0)), "alreadyConfirmed")
        XCTAssertEqual(s(.failed), "failed")
        XCTAssertEqual(s(.notDue("13:00")), "notDue")
        XCTAssertEqual(s(.expired), "expired")
    }

    func testWidgetStateToDisplay() {
        XCTAssertEqual(WidgetRules.checkIn(state: "", hasOccurrence: false, stale: false), .none)
        XCTAssertEqual(WidgetRules.checkIn(state: "pending", hasOccurrence: false, stale: false), .none)
        XCTAssertEqual(WidgetRules.checkIn(state: "pending", hasOccurrence: true, stale: true), .stale, "stale: no button")
        XCTAssertEqual(WidgetRules.checkIn(state: "pending", hasOccurrence: true, stale: false), .pending)
        XCTAssertEqual(WidgetRules.checkIn(state: "alreadyConfirmed", hasOccurrence: true, stale: false), .confirmed)
        XCTAssertEqual(WidgetRules.checkIn(state: "queued", hasOccurrence: true, stale: false), .queued)
        XCTAssertEqual(WidgetRules.checkIn(state: "???", hasOccurrence: true, stale: false), .other)
    }

    // MARK: redaction and stale

    func testRedactionDecision() {
        XCTAssertTrue(WidgetRules.hidesDetail(hideSensitive: true, privacy: false), "the app asked to hide")
        XCTAssertTrue(WidgetRules.hidesDetail(hideSensitive: false, privacy: true), "locked device")
        XCTAssertFalse(WidgetRules.hidesDetail(hideSensitive: false, privacy: false), "unlocked and allowed")
        XCTAssertTrue(WidgetEntry(date: t0).hideSensitive, "default: protect")
    }

    func testStaleAfterFifteenMinutes() {
        XCTAssertFalse(WidgetRules.isStale(updatedAt: t0, now: t0.addingTimeInterval(15 * 60)))
        XCTAssertTrue(WidgetRules.isStale(updatedAt: t0, now: t0.addingTimeInterval(15 * 60 + 1)))
        XCTAssertTrue(WidgetRules.isStale(updatedAt: nil, now: t0), "never written is old, never live")
        var e = WidgetEntry(date: t0.addingTimeInterval(16 * 60)); e.updatedAt = t0; e.occurrenceId = "x"; e.state = "pending"
        XCTAssertEqual(e.checkIn(), .stale)
    }

    func testLevelsFollowSeverityAndMatchTheApp() {
        for m in [0, 29, 30, 60, 61, 130] {
            let w = WidgetLevel(minutes: m), a = OverdueLevel(minutes: m)
            switch (w, a) {
            case (.light, .light), (.medium, .medium), (.heavy, .heavy): break
            default: XCTFail("minutes \(m): widget \(w) vs app \(a)")
            }
        }
        XCTAssertEqual(WidgetLevel.heavy.key, "widget_level_heavy", "the severity WORD is a key, not colour alone")
    }

    func testLanguageResolution() {
        XCTAssertEqual(W.resolve(raw: "en", preferred: ["vi-VN"]), "en")
        XCTAssertEqual(W.resolve(raw: "system", preferred: ["ja-JP"]), "ja")
        XCTAssertEqual(W.resolve(raw: nil, preferred: ["fr-FR"]), "vi", "unsupported device language: Vietnamese")
    }

    // MARK: deep links

    func testDeepLinksIncludingNewOnes() {
        XCTAssertEqual(DeepLink.route(for: WidgetLink.checkIn("oc-1"))?.route, .checkIn("oc-1"))
        XCTAssertEqual(WidgetLink.checkIn(nil), WidgetLink.home)
        XCTAssertEqual(DeepLink.route(for: WidgetLink.overdue)?.route, .overdue)
        XCTAssertEqual(DeepLink.route(for: WidgetLink.help)?.tab, .home)
        XCTAssertNil(DeepLink.route(for: WidgetLink.help)?.route, "Help only opens Home: a link never sends")
        XCTAssertEqual(DeepLink.route(for: URL(string: "familyhug:///family")!)?.tab, .family)
        XCTAssertEqual(DeepLink.route(for: WidgetLink.schedules)?.tab, .schedules)
        XCTAssertNil(DeepLink.route(for: URL(string: "https://example.com/help")!))
        XCTAssertEqual(WidgetLink.tel("0900 000-000")?.absoluteString, "tel:0900000000")
        XCTAssertNil(WidgetLink.tel("abc"))
    }

    // MARK: App Group round trip

    func testEntryReadsWhatThePublisherWrote() {
        let o = Occurrence(id: "oc-7", question: "Q?", actionLabel: "Go", recipients: ["A", "B"], status: .pending)
        WidgetPublisher.publishCheckIn(o, state: .pending, hideSensitive: false)
        WidgetPublisher.publishFamily(name: "Nhà", confirmed: 2, pending: 1, overdue: 1, nextTime: nil, nextQuestion: nil, callName: "Hà", callPhone: "09",
                                      overdueList: [OverdueItem(name: "Na", minutes: 70)], schedules: [ScheduleItem(time: "08:00", question: "Q")])
        let e = WidgetEntry.load()
        XCTAssertEqual(e.occurrenceId, "oc-7"); XCTAssertEqual(e.recipients, ["A", "B"]); XCTAssertEqual(e.state, "pending")
        XCTAssertEqual(e.overdueList, [OverdueItem(name: "Na", minutes: 70)]); XCTAssertEqual(e.schedules.first?.time, "08:00")
        XCTAssertFalse(e.hideSensitive); XCTAssertFalse(e.checkInStale()); XCTAssertFalse(e.familyStale())
        XCTAssertEqual(e.total, 4)
        WidgetPublisher.clear()
        XCTAssertTrue(WidgetEntry.load().overdueList.isEmpty, "sign-out leaves nothing readable")
    }

    func testNextSchedulesAreTheNextThreeAndSkipPaused() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 9, minute: 0))!
        func s(_ id: String, _ m: Int, paused: Bool = false) -> Schedule {
            var x = Schedule(id: id, familyId: "f", memberIds: [], kind: .health, minutes: m, weekdays: ScheduleRules.everyDay); x.active = !paused; return x
        }
        let r = NextSchedules.upcoming([s("a", 480), s("b", 720), s("c", 1050), s("d", 600, paused: true), s("e", 1200)], now: now, calendar: cal)
        XCTAssertEqual(r.map(\.time), ["12:00", "17:30", "20:00"], "08:00 already passed (it is tomorrow), 10:00 is paused")
    }

    // MARK: Live Activities

    func testHelpPhaseFromServerState() {
        XCTAssertEqual(LiveActivityMapping.helpPhase(.active, now: t0), .sent)
        XCTAssertEqual(LiveActivityMapping.helpPhase(.acknowledged, now: t0), .acknowledged(by: nil, at: t0))
        XCTAssertEqual(LiveActivityMapping.helpPhase(.resolved, now: t0), .resolved)
        XCTAssertEqual(LiveActivityMapping.helpPhase(.cancelled, now: t0), .cancelled)
    }

    func testCheckInPhaseFromViewModelState() {
        func p(_ s: HeroState) -> CheckInDueAttributes.Phase? { LiveActivityMapping.checkInPhase(s)?.phase }
        XCTAssertEqual(p(.pending), .due(until: nil))
        XCTAssertEqual(p(.failed), .due(until: nil), "not accepted by the server: still due")
        XCTAssertEqual(p(.submitting), .sending)
        XCTAssertEqual(p(.queued), .queued)
        XCTAssertEqual(p(.confirmed(t0)), .confirmed(at: t0))
        XCTAssertEqual(p(.expired), .expired)
        XCTAssertNil(LiveActivityMapping.checkInPhase(.alreadyConfirmed(t0)), "not pending: no card")
        XCTAssertNil(LiveActivityMapping.checkInPhase(.notDue("13:00")))
        XCTAssertEqual(LiveActivityMapping.checkInPhase(.confirmed(t0))?.ending, true)
        XCTAssertEqual(LiveActivityMapping.checkInPhase(.expired)?.ending, true)
        XCTAssertEqual(LiveActivityMapping.checkInPhase(.pending)?.ending, false)
    }

    func testManagerIsANoOpWhenActivitiesAreDisabled() async {
        let m = LiveActivityManager()
        m.isEnabled = { false }
        XCTAssertFalse(m.startHelp(requestId: "r-1", sentAt: t0), "disabled: nothing starts, nothing throws")
        await m.updateHelp(.sent)
        await m.endHelp(.resolved)
        await m.syncCheckIn(occurrenceId: "oc", question: "Q", phase: .due(until: nil), ending: false)
        await m.endAll()
        XCTAssertFalse(m.helpActivities.contains { $0.attributes.requestId == "r-1" })
        XCTAssertFalse(m.checkInActivities.contains { $0.attributes.occurrenceId == "oc" })
    }

    func testActivityStateRoundTripsThroughCodable() throws {
        let s = HelpRequestAttributes.ContentState(phase: .acknowledged(by: "Hà", at: t0), updatedAt: t0)
        XCTAssertEqual(try JSONDecoder().decode(HelpRequestAttributes.ContentState.self, from: JSONEncoder().encode(s)), s)
        let c = CheckInDueAttributes.ContentState(phase: .confirmed(at: t0), updatedAt: t0)
        XCTAssertEqual(try JSONDecoder().decode(CheckInDueAttributes.ContentState.self, from: JSONEncoder().encode(c)), c)
    }
}

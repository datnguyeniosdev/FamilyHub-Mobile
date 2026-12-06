import XCTest
@testable import FamilyHug

@MainActor
final class WidgetTests: XCTestCase {
    private var store: UserDefaults { UserDefaults(suiteName: WidgetPublisher.groupId)! }

    func testDeepLinks() {
        XCTAssertEqual(DeepLink.route(for: URL(string: "familyhug:///checkin/oc-1")!)?.route, .checkIn("oc-1"))
        XCTAssertEqual(DeepLink.route(for: URL(string: "familyhug:///schedules")!)?.tab, .schedules)
        XCTAssertEqual(DeepLink.route(for: URL(string: "familyhug:///")!)?.tab, .home)
        XCTAssertNil(DeepLink.route(for: URL(string: "https://example.com/checkin/1")!), "only our scheme")
    }

    func testConfirmedIsWrittenOnlyWithARealConfirmedState() {
        let o = Occurrence(id: "oc-1", question: "Q", actionLabel: "A", recipients: [], status: .pending)
        WidgetPublisher.publishCheckIn(o, state: .pending)
        XCTAssertEqual(store.string(forKey: "checkInState"), "pending")
        WidgetPublisher.publishCheckIn(o, state: .submitting)
        XCTAssertEqual(store.string(forKey: "checkInState"), "queued", "sending is shown as waiting, never as confirmed")
        WidgetPublisher.publishCheckIn(o, state: .queued)
        XCTAssertEqual(store.string(forKey: "checkInState"), "queued")
        XCTAssertFalse((store.string(forKey: "updatedAt") ?? "").isEmpty, "stale detection needs the time")
        let at = Date()
        WidgetPublisher.publishCheckIn(o, state: .confirmed(at))
        XCTAssertEqual(store.string(forKey: "checkInState"), "confirmed")
        XCTAssertFalse((store.string(forKey: "confirmedAt") ?? "").isEmpty)
    }

    func testPendingConfirmIsTakenOnce() {
        store.set("oc-9", forKey: "pendingConfirmId")
        XCTAssertEqual(WidgetPublisher.takePendingConfirm(), "oc-9")
        XCTAssertNil(WidgetPublisher.takePendingConfirm(), "a widget request is sent once")
    }

    func testSignOutClearsEverythingReadable() {
        WidgetPublisher.publishFamily(name: "Nhà", confirmed: 2, pending: 1, overdue: 1, nextTime: "08:00", nextQuestion: "Q", callName: "Hà", callPhone: "0900000000")
        WidgetPublisher.clear()
        XCTAssertEqual(store.string(forKey: "familyName"), "")
        XCTAssertEqual(store.string(forKey: "callPhone"), "")
        XCTAssertEqual(store.integer(forKey: "overdueCount"), 0)
    }
}

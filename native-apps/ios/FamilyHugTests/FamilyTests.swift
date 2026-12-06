import XCTest
@testable import FamilyHug

@MainActor
final class FamilyTests: XCTestCase {
    /// These tests assert the Vietnamese source text; tr() would follow the simulator language otherwise.
    override func setUp() { UserDefaults.standard.set("vi", forKey: "fh.lang") }
    func testDashboardCounts() {
        let o = FamilyStore(demo: true).overview("nguyen")
        XCTAssertEqual(o.total, 5)
        XCTAssertEqual(o.confirmed, 2)
        XCTAssertEqual(o.pending, 1)
        XCTAssertEqual(o.overdue, 2)
    }

    func testOverdueMostOverdueFirst() {
        let o = FamilyStore(demo: true).overview("nguyen")
        XCTAssertEqual(o.overdueSorted.map(\.id), ["kid", "teen"])
        XCTAssertEqual(OverdueLevel(minutes: 130), .heavy)
        XCTAssertEqual(OverdueLevel(minutes: 45), .medium)
        XCTAssertEqual(OverdueLevel(minutes: 10), .light)
        XCTAssertEqual(overdueLabel(130), "2 giờ 10")
    }

    func testOtherFamilyIsSeparate() {
        let o = FamilyStore(demo: true).overview("ngoai")
        XCTAssertEqual(o.members.map(\.id), ["cu"])
        XCTAssertEqual(o.overdue, 0)
    }

    func testRemindSendsOnceWhileSending() async {
        let s = FamilyStore(latency: .milliseconds(30), demo: true)
        async let a: Void = s.remind("kid")
        async let b: Void = s.remind("kid")
        _ = await (a, b)
        XCTAssertEqual(s.sentCount, 1)
        XCTAssertEqual(s.reminder("kid").state, .sent)
        XCTAssertNotNil(s.reminder("kid").at)
    }

    func testRemindFailureIsNotSuccessAndRetryWorks() async {
        let s = FamilyStore(latency: .milliseconds(1), demo: true)
        s.offline = true
        await s.remind("kid")
        XCTAssertEqual(s.reminder("kid").state, .failed)
        XCTAssertEqual(s.sentCount, 0)
        s.offline = false
        await s.remind("kid")
        XCTAssertEqual(s.reminder("kid").state, .sent)
        XCTAssertEqual(s.reminder("teen").state, .idle)
    }

    func testHelpIsNeverQueued() async {
        let h = HelpModel(latency: .milliseconds(1), demo: true)
        h.offline = true
        await h.send()
        XCTAssertEqual(h.state, .failed)
        h.offline = false
        await h.send()
        guard case .sent = h.state else { return XCTFail("expected sent, got \(h.state)") }
    }
}

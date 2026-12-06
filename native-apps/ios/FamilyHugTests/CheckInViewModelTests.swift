import XCTest
@testable import FamilyHug

@MainActor
final class CheckInViewModelTests: XCTestCase {
    func testConfirmShowsSuccessOnlyAfterServerAccepted() async {
        let repo = InMemoryCheckInRepository(latency: .milliseconds(1))
        let m = CheckInViewModel(id: "oc-demo", repo: repo)
        await m.load()
        XCTAssertEqual(m.state, .pending)
        await m.confirm()
        guard case .confirmed = m.state else { return XCTFail("expected confirmed, got \(m.state)") }
    }

    func testOfflineIsWaitingNeverSuccess() async {
        let repo = InMemoryCheckInRepository(latency: .milliseconds(1))
        await repo.setOffline(true)
        let m = CheckInViewModel(id: "oc-demo", repo: repo)
        await m.load()
        await m.confirm()
        XCTAssertEqual(m.state, .queued)
    }

    func testExpiredCannotBeConfirmed() async {
        let repo = InMemoryCheckInRepository(latency: .milliseconds(1))
        let m = CheckInViewModel(id: "oc-old", repo: repo)
        await m.load()
        XCTAssertEqual(m.state, .expired)
        await m.confirm()
        XCTAssertEqual(m.state, .expired)
    }

    func testRepeatTapWhileSendingIsIgnored() async {
        let repo = InMemoryCheckInRepository(latency: .milliseconds(50))
        let m = CheckInViewModel(id: "oc-demo", repo: repo)
        await m.load()
        async let a: Void = m.confirm()
        async let b: Void = m.confirm()
        _ = await (a, b)
        guard case .confirmed = m.state else { return XCTFail("got \(m.state)") }
    }
}

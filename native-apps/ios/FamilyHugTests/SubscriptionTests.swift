import XCTest
@testable import FamilyHug

@MainActor
final class SubscriptionTests: XCTestCase {
    func testNothingIsAssumedBeforeTheServerAnswers() {
        let s = SubscriptionStore()
        XCTAssertNil(s.plan); XCTAssertNil(s.limits); XCTAssertFalse(s.loaded)
        XCTAssertTrue(s.canAddMember(currentCount: 99), "no pre-check without a server answer: the server decides")
        lang("en"); XCTAssertEqual(s.planTitle, "Loading plan…"); XCTAssertEqual(s.spokenSummary, "Loading plan…")
    }

    func testLimitsAreExactlyWhatTheServerSays() {
        let s = SubscriptionStore()
        s.apply(["plan": "free", "status": "active", "max_families": 1, "max_members": 2, "history_days": 30])
        XCTAssertEqual(s.plan, .free)
        XCTAssertEqual(s.limits, PlanLimits(members: 2, families: 1, historyDays: 30))
        XCTAssertTrue(s.canAddMember(currentCount: 1)); XCTAssertFalse(s.canAddMember(currentCount: 2))
        s.apply(["plan": "family_plus", "status": "active", "max_families": 5, "max_members": 20, "history_days": 0])
        XCTAssertEqual(s.plan, .familyPlus)
        XCTAssertTrue(s.canAddMember(currentCount: 19)); XCTAssertFalse(s.canAddMember(currentCount: 20))
        XCTAssertEqual(s.limits?.historyDays, 0)                          // 0 = unlimited
        lang("en"); XCTAssertTrue(s.spokenSummary.contains("history kept: Unlimited"), s.spokenSummary)
    }

    func testNoMemberLimitInTheAnswerMeansNoClientPreCheck() {
        let s = SubscriptionStore()
        s.apply(["plan": "free", "status": "none", "max_families": 1, "history_days": 30])   // older server: no max_members
        XCTAssertNil(s.limits?.members)
        XCTAssertTrue(s.canAddMember(currentCount: 50))
        s.clear(); XCTAssertFalse(s.loaded)                                                 // sign-out forgets the account's plan
    }

    func testPlanLimitReachedDetailsBecomeWords() {
        lang("en")
        let e = APIError(status: 403, code: "PLAN_LIMIT_REACHED", details: ["limit": "members", "max": "2", "used": "2", "plan": "free"])
        XCTAssertEqual(PlanLimitText.text(e.details), "The Free plan allows up to 2 members. You have added 2.")
        XCTAssertEqual(PlanLimitText.text([:]), "Your plan has reached its limit.")
        let c = PopupCenter(); c.report(e)
        XCTAssertEqual(c.current, .planLimit("The Free plan allows up to 2 members. You have added 2."))
    }

    override func tearDown() { lang("vi") }   // the other suites assert Vietnamese copy
    private func lang(_ c: String) { UserDefaults.standard.set(c, forKey: "fh.lang") }

    func testServerPlanLimitErrorBecomesAPopup() {
        let c = PopupCenter()
        c.report(APIError(status: 403, code: "PLAN_LIMIT_REACHED"))
        guard case .planLimit = c.current else { return XCTFail("got \(String(describing: c.current))") }
        c.report(APIError(status: 401, code: "UNAUTHORIZED"))
        XCTAssertEqual(c.current, .sessionExpired)
        c.report(NetworkError())
        XCTAssertEqual(c.current, .offline)
    }
}

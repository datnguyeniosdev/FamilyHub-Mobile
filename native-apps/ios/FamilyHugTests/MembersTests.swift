import XCTest
@testable import FamilyHug

@MainActor
final class MembersTests: XCTestCase {
    /// These tests assert the Vietnamese source text; tr() would follow the simulator language otherwise.
    override func setUp() { UserDefaults.standard.set("vi", forKey: "fh.lang") }
    private func store() -> MembersStore { MembersStore(roster: Demo.roster, latency: .milliseconds(1)) }

    func testSeedsFromRoster() {
        let s = store()
        XCTAssertEqual(s.members(of: "nguyen").map(\.id).sorted(), ["ba", "kid", "me", "ong", "teen"])
        XCTAssertEqual(s.member("ba")?.mode, .senior)
        XCTAssertEqual(s.member("me")?.role, .admin)
    }

    func testLastAdminCannotBeDemotedOrRemoved() {
        let s = store()
        XCTAssertNil(s.setRole("ong", .member))               // two admins in "nguyen": fine
        XCTAssertEqual(s.setRole("me", .caregiver), MemberRules.lastAdmin)
        XCTAssertEqual(s.member("me")?.role, .admin)
        XCTAssertEqual(s.remove("me", currentUserId: "x"), MemberRules.lastAdmin)
        XCTAssertNotNil(s.member("me"))
        XCTAssertNil(s.setRole("ong", .admin))                // promote again
        XCTAssertNil(s.setRole("me", .caregiver))             // now allowed
    }

    func testAdminsAreCountedPerFamily() {
        let s = store()   // "cu" is the only admin of "ngoai" even though nguyen has several
        XCTAssertEqual(s.setRole("cu", .member), MemberRules.lastAdmin)
    }

    func testCannotRemoveSelfAndRemoveUndo() {
        let s = store()
        XCTAssertEqual(s.remove("ba", currentUserId: "ba"), MemberRules.removeSelf)
        XCTAssertNil(s.remove("ba", currentUserId: "me"))
        XCTAssertNil(s.member("ba"))
        s.undoRemove()
        XCTAssertEqual(s.members(of: "nguyen").first?.id, "ba")
        XCTAssertNil(s.removedUndo)
    }

    func testPermissions() {
        XCTAssertTrue(UserRole.admin.canAddMembers && UserRole.guardian.canAddMembers)
        XCTAssertFalse(UserRole.caregiver.canAddMembers || UserRole.viewer.canAddMembers || UserRole.member.canAddMembers)
        XCTAssertTrue(UserRole.admin.canChangeRoles)
        XCTAssertFalse(UserRole.guardian.canChangeRoles)
    }

    func testModeNeverChangesRole() {
        let s = store()
        s.setMode("ba", .kids)
        XCTAssertEqual(s.member("ba")?.mode, .kids)
        XCTAssertEqual(s.member("ba")?.role, .member)
    }

    func testSosAlwaysPassesAndPrefsGate() {
        var p = MemberNotificationPrefs(reminders: false, overdueAlerts: false, sound: false, quietHours: true, confirmations: false)
        XCTAssertTrue(p.sosAlerts)
        for h in [3, 12, 23] { XCTAssertTrue(MemberNotificationPolicy.shouldNotify(.sos, p, hour: h)) }
        XCTAssertFalse(MemberNotificationPolicy.shouldNotify(.reminder, p, hour: 12))
        p.reminders = true
        XCTAssertTrue(MemberNotificationPolicy.shouldNotify(.reminder, p, hour: 12))
        XCTAssertFalse(MemberNotificationPolicy.shouldNotify(.reminder, p, hour: 23))   // quiet hours
        XCTAssertFalse(MemberNotificationPolicy.shouldNotify(.confirmed, p, hour: 12))  // Peace of Mind
        p.confirmations = true; p.quietHours = false
        XCTAssertTrue(MemberNotificationPolicy.shouldNotify(.confirmed, p, hour: 23))
    }

    func testValidation() {
        XCTAssertNotNil(MemberRules.name(" a "))
        XCTAssertNil(MemberRules.name("Út"))
        XCTAssertNil(MemberRules.phone("0912345678"))
        for bad in ["912345678", "091234567", "09123456789", "09123x5678", ""] { XCTAssertNotNil(MemberRules.phone(bad), bad) }
    }

    func testAddAppearsOnlyAfterServerAndRejectsInvalid() async {
        let s = store()
        let bad = await s.add(familyId: "nguyen", name: "A", phone: "1", role: .member, mode: .standard)
        if case .success = bad { XCTFail("invalid must fail") }
        XCTAssertEqual(s.members(of: "nguyen").count, 5)
        let ok = await s.add(familyId: "nguyen", name: " Cô Út ", phone: "0987654321", role: .viewer, mode: .kids)
        guard case .success(let m) = ok else { return XCTFail() }
        XCTAssertEqual(m.name, "Cô Út")
        XCTAssertEqual(s.member(m.id)?.role, .viewer)
        XCTAssertEqual(s.members(of: "nguyen").count, 6)
    }

    func testPairCodeSingleUseExpiryAndRevoke() {
        var t = Date(timeIntervalSince1970: 1_000_000)
        let s = MembersStore(roster: Demo.roster, latency: .zero, now: { t })
        let c = s.issuePairCode(for: "ba")
        XCTAssertEqual(c.code.count, 6)
        XCTAssertEqual(s.issuePairCode(for: "ba").memberId, "ba")   // replaces the old one
        t = t.addingTimeInterval(MembersStore.pairTTL + 1)
        XCTAssertNil(s.claim(s.pairCodes["ba"]!.code))               // expired
        let c2 = s.issuePairCode(for: "ba")
        XCTAssertEqual(s.claim(c2.code), "ba")
        XCTAssertNil(s.claim(c2.code))                               // single use
        XCTAssertTrue(s.hasDevice("ba"))
        s.revokeDevice("ba")
        XCTAssertFalse(s.hasDevice("ba"))
    }

    func testInviteRenewAndRevoke() {
        let s = store()
        let f = Demo.families[0]
        let i = s.invite(for: f)
        XCTAssertEqual(s.invite(for: f), i)   // created once
        s.revokeInvite(familyId: f.id)
        XCTAssertTrue(s.invite(for: f).isDead(Date()))
        XCTAssertFalse(s.renewInvite(for: f).isDead(Date()))
    }
}

import XCTest
@testable import FamilyHug

@MainActor
final class ActivitySettingsTests: XCTestCase {
    override func setUp() { UserDefaults.standard.set("vi", forKey: "fh.lang") }   // these tests assert Vietnamese copy
    private func date(_ h: Int) -> Date { Calendar.current.date(from: DateComponents(year: 2026, month: 6, day: 1, hour: h, minute: 30))! }
    /// A store with two contacts the person "typed in" (there are no built-in contacts).
    private func settings() -> SettingsStore {
        let s = SettingsStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        _ = s.addContact(.init(name: "Hà", phone: "0901234569")); _ = s.addContact(.init(name: "Minh", phone: "0901234580"))
        return s
    }

    // NotificationPolicy
    func testQuietHoursWindow() {
        XCTAssertTrue(NotificationPolicy.inQuietHours(date(22)))
        XCTAssertTrue(NotificationPolicy.inQuietHours(date(5)))
        XCTAssertFalse(NotificationPolicy.inQuietHours(date(6)))
        XCTAssertFalse(NotificationPolicy.inQuietHours(date(21)))
    }
    func testSosAlwaysPassesEvenInQuietHoursAndWithEverythingOff() {
        let p = NotificationPrefs(reminders: false, overdueAlerts: false, sound: false, quietHours: true, confirmations: false)
        XCTAssertTrue(NotificationPolicy.shouldNotify(.sos, p, at: date(23)))
        XCTAssertTrue(p.sosAlerts)
    }
    func testQuietHoursSilenceOthersOnlyWhenEnabled() {
        var p = NotificationPrefs(); p.confirmations = true
        XCTAssertTrue(NotificationPolicy.shouldNotify(.reminder, p, at: date(23)))
        p.quietHours = true
        for k in [NotificationKind.reminder, .overdue, .confirmed] { XCTAssertFalse(NotificationPolicy.shouldNotify(k, p, at: date(23))) }
        XCTAssertTrue(NotificationPolicy.shouldNotify(.reminder, p, at: date(12)))
    }
    func testConfirmationsOffByDefault() { XCTAssertFalse(NotificationPolicy.shouldNotify(.confirmed, .init(), at: date(12))) }

    // Contacts: first is primary
    func testPrimaryContactRules() {
        let s = settings()
        XCTAssertEqual(s.primary?.name, "Hà")
        XCTAssertNil(s.addContact(.init(name: "Lan", phone: "0911111111")))
        XCTAssertEqual(s.addContact(.init(name: "Lan 2", phone: "0911111111")), "Số này đã có trong danh sách.")
        s.makePrimary(s.contacts[2])
        XCTAssertEqual(s.primary?.name, "Lan"); XCTAssertEqual(s.contacts.count, 3)
        let gone = s.primary!; s.removeContact(gone)
        XCTAssertEqual(s.primary?.name, "Hà")
        s.insertContact(gone, at: 0)                    // undo restores primary
        XCTAssertEqual(s.primary?.name, "Lan")
    }
    func testContactCapAndValidation() {
        let s = settings()
        for i in 0..<3 { XCTAssertNil(s.addContact(.init(name: "N\(i)", phone: "090000000\(i)"))) }
        XCTAssertEqual(s.contacts.count, 5)
        XCTAssertNotNil(s.addContact(.init(name: "Extra", phone: "0999999999")))
        XCTAssertNotNil(ContactRules.phone("12345")); XCTAssertNil(ContactRules.phone("0901234567"))
        XCTAssertNotNil(ContactRules.name("A"))
    }
    func testContactsPersist() {
        let d = UserDefaults(suiteName: UUID().uuidString)!
        let a = SettingsStore(defaults: d)
        XCTAssertTrue(a.contacts.isEmpty)               // no demo contacts: the person adds their own
        XCTAssertNil(a.addContact(.init(name: "Hà", phone: "0901234569"))); XCTAssertNil(a.addContact(.init(name: "Minh", phone: "0901234580")))
        a.makePrimary(a.contacts[1]); a.textScaleIndex = 2
        let b = SettingsStore(defaults: d)
        XCTAssertEqual(b.primary?.name, "Minh"); XCTAssertEqual(b.textScaleIndex, 2)
    }
    func testLastAdminCannotLeave() {
        XCTAssertFalse(ContactRules.canLoseAdmin(roles: ["me": .admin, "ba": .member], target: "me"))
        XCTAssertTrue(ContactRules.canLoseAdmin(roles: ["me": .admin, "ong": .admin], target: "me"))
        let s = settings(); s.transferOwner(from: "me", to: "ba")
        XCTAssertEqual(s.role(of: "ba"), .admin); XCTAssertEqual(s.role(of: "me"), .member)
    }
    func testExportOnlyOwnData() {
        let s = settings(); s.phone = "0901234569"
        let e = ActivityEvent(id: "x", familyId: "nguyen", memberId: "me", kind: .confirmed, at: Date(timeIntervalSince1970: 0))
        let json = s.exportJSON(name: "Mẹ Hà", ownEvents: [e])
        XCTAssertTrue(json.contains("\"confirmed\"")); XCTAssertTrue(json.contains("0901234569"))
    }

    // History filters and visibility
    func testFiltersAndRoleVisibility() {
        let a = ActivityStore(seed: true)
        let admin = a.visible(familyId: "nguyen", userId: "me", role: .admin)
        XCTAssertEqual(admin.count, 7)                   // e7 belongs to another family
        XCTAssertEqual(admin.filter(ActivityFilter.sos.matches).count, 2)
        XCTAssertEqual(admin.filter(ActivityFilter.overdue.matches).map(\.id), ["e5"])
        let member = a.visible(familyId: "nguyen", userId: "ba", role: .member)
        XCTAssertEqual(Set(member.map(\.id)), ["e1", "e2", "e8"])   // own events and every SOS
        XCTAssertEqual(admin, admin.sorted { $0.at > $1.at })       // newest first
    }
    func testMarkReadAndMarkAll() {
        let a = ActivityStore(seed: true)
        XCTAssertEqual(a.unreadCount(familyId: "nguyen", userId: "me", role: .admin), 4)
        a.markRead("e2"); XCTAssertEqual(a.unreadCount(familyId: "nguyen", userId: "me", role: .admin), 3)
        a.markAllRead(familyId: "nguyen", userId: "me", role: .admin)
        XCTAssertEqual(a.unreadCount(familyId: "nguyen", userId: "me", role: .admin), 0)
    }

    // In-place actions: only after the server accepted; failures are never queued
    func testAcknowledgeIsIdempotentAndWaitsForServer() async {
        let a = ActivityStore(seed: true, transport: { _ in true })
        await a.acknowledge("e8", by: "me"); await a.acknowledge("e8", by: "me")
        XCTAssertEqual(a.event("e8")?.acks.filter { $0.memberId == "me" }.count, 1)
        let b = ActivityStore(seed: true, transport: { _ in false })
        await b.acknowledge("e8", by: "me")
        XCTAssertEqual(b.event("e8")?.acks.count, 0)
    }
    func testSosFailureIsNotRecordedNorQueued() async {
        var ok = false
        let a = ActivityStore(seed: false, transport: { _ in ok })
        await a.sendSos(familyId: "nguyen", me: "me")
        XCTAssertEqual(a.sosState, .failed); XCTAssertTrue(a.events.isEmpty)
        ok = true                                       // the server coming back must not replay the old tap
        XCTAssertTrue(a.events.isEmpty)
        await a.sendSos(familyId: "nguyen", me: "me")
        guard case .sent = a.sosState else { return XCTFail("expected sent") }
        XCTAssertEqual(a.events.count, 1)
    }
    func testRemindStatesAndOverdueClearsOnConfirm() async {
        let a = ActivityStore(seed: true)
        XCTAssertEqual(a.overdueMembers(familyId: "nguyen").map(\.member.id), ["kid"])
        await a.remind("kid", familyId: "nguyen")
        guard case .sent = a.reminder("kid") else { return XCTFail("expected sent") }
        a.record(.confirmed, familyId: "nguyen", memberId: "kid")
        XCTAssertTrue(a.overdueMembers(familyId: "nguyen").isEmpty)
    }
}

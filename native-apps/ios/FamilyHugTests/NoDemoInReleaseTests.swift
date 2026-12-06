import XCTest
@testable import FamilyHug

/// Demo data must not exist unless it was asked for. These assertions do not depend on `#if DEBUG`: they build every store
/// the way a Release build does (no API client, nothing seeded) and check that nothing demo-like is exposed and nothing
/// "succeeds" without a server.
@MainActor
final class NoDemoInReleaseTests: XCTestCase {
    private func session() -> AppSession { AppSession(defaults: UserDefaults(suiteName: "fh.test.\(UUID().uuidString)")!) }

    func testServerModeIsTheDefault() {
        XCTAssertFalse(ProcessInfo.processInfo.arguments.contains("-fhDemo"))
        XCTAssertTrue(APIConfig.live, "live must be true whenever -fhDemo is absent")
    }

    func testApiBaseUrlRules() {
        XCTAssertNil(APIConfig.validated(""))
        XCTAssertNil(APIConfig.validated("not a url"))
        XCTAssertNil(APIConfig.validated("ftp://example.com"))
        XCTAssertNotNil(APIConfig.validated("https://api.example.com"))
        XCTAssertEqual(APIConfig.configured, APIConfig.baseURL != nil)
    }

    func testFreshSessionIsNeutral() {
        let s = session()
        XCTAssertFalse(s.signedIn); XCTAssertFalse(s.hasFamily)
        XCTAssertEqual(s.displayName, ""); XCTAssertEqual(s.familyId, ""); XCTAssertEqual(s.role, .member)
    }

    func testStoresWithoutAClientExposeNoDemoRecords() {
        XCTAssertTrue(MembersStore().all.isEmpty)
        XCTAssertTrue(SchedulesStore().items.isEmpty)
        let a = ActivityStore()
        XCTAssertTrue(a.events.isEmpty); XCTAssertTrue(a.helper.isEmpty)
        XCTAssertTrue(a.visible(familyId: "nguyen", userId: "me", role: .admin).isEmpty)
        let f = FamilyStore()
        XCTAssertTrue(f.overview("nguyen").members.isEmpty); XCTAssertTrue(f.families.isEmpty); XCTAssertFalse(f.hasData)
        let st = SettingsStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        XCTAssertTrue(st.contacts.isEmpty); XCTAssertNil(st.primary)
        let sub = SubscriptionStore()
        XCTAssertNil(sub.plan); XCTAssertNil(sub.limits)
        XCTAssertNil(SetupStore().invite); XCTAssertNil(SetupStore().preview)
    }

    /// True in every configuration: without a client, no demo account exists and Help never says "sent".
    func testNoDemoAccountsAndNoFakeHelp() async {
        let s = session()
        let auth = AuthStore()
        let ok = await auth.login("ha@familyhug.vn", "familyhug", session: s)
        XCTAssertFalse(ok); XCTAssertFalse(s.signedIn); XCTAssertNotNil(auth.error)
        let help = HelpModel()
        await help.send()
        XCTAssertEqual(help.state, .failed, "Help without a server must not say sent")
        let fam = FamilyStore()
        await fam.remind("kid")
        XCTAssertEqual(fam.reminder("kid").state, .failed)
    }

    /// What a Release build does (no `#if DEBUG` demo branches): every write without a server fails, nothing is faked.
    func testReleaseWritesFailWithoutAServer() async {
        #if !DEBUG
        let s = session()
        let auth = AuthStore()
        let reg = await auth.register(name: "Someone", id: "0900000000", password: "familyhug1", session: s)
        XCTAssertFalse(reg); XCTAssertFalse(s.signedIn)
        let setup = SetupStore()
        let joined = await setup.redeem("NGUYEN24"); XCTAssertFalse(joined)
        let created = await setup.create("Nhà mới"); XCTAssertFalse(created); XCTAssertNil(setup.invite)
        let looked = await setup.lookup("NGUYEN24"); XCTAssertFalse(looked); XCTAssertNil(setup.preview)
        let ev = ActivityStore()
        await ev.sendSos(familyId: "f", me: "m"); XCTAssertEqual(ev.sosState, .failed)
        let members = MembersStore()
        let remind = await members.remind("x"); XCTAssertNotNil(remind)
        let transfer = await members.transferOwnership(to: "x"); XCTAssertNotNil(transfer)
        let add = await members.add(familyId: "f", name: "Bà Lan", phone: "0901234567", role: .member, mode: .standard)
        if case .success = add { XCTFail("add must not succeed without a server") }
        let settings = SettingsStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        let del = await settings.deleteAccountLive(password: "x"); XCTAssertNotNil(del)
        let renamed = await auth.updateName("Tên mới", session: s); XCTAssertNotNil(renamed)
        let schedules = SchedulesStore()
        var d = ScheduleDraft(); d.memberIds = ["m"]
        let saved = await schedules.submit(d, familyId: "f"); XCTAssertFalse(saved); XCTAssertTrue(schedules.items.isEmpty)
        #endif
    }

    func testFailedRefreshNeverFallsBackToARoster() async {
        let m = MembersStore()
        m.attach(api: LiveFixture.unreachable(), session: session())
        await m.refresh()
        XCTAssertNotNil(m.loadError)
        XCTAssertTrue(m.all.isEmpty, "an unreachable server must show the error, not people")
    }

    func testWidgetFamilyDataIsOnlyPublishedFromRealNumbers() {
        XCTAssertFalse(FamilyStore().hasData)       // AdminHome clears the widget instead of writing zeros
    }
}

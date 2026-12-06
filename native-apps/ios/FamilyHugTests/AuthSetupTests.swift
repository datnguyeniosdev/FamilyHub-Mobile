import XCTest
@testable import FamilyHug

@MainActor
final class AuthSetupTests: XCTestCase {
    /// These tests assert the Vietnamese source text; tr() would follow the simulator language otherwise.
    override func setUp() { UserDefaults.standard.set("vi", forKey: "fh.lang") }
    private func session() -> AppSession { AppSession(defaults: UserDefaults(suiteName: "fh.test.\(UUID())")!) }
    private func auth() -> AuthStore { let a = AuthStore(); a.seedDemo(); a.latency = .zero; return a }
    private func setup() -> SetupStore { let s = SetupStore(); s.latency = .zero; return s }

    func testValidation() {
        XCTAssertNotNil(AuthRules.name(" a "))
        XCTAssertNil(AuthRules.name("Hà"))
        XCTAssertNil(AuthRules.identifier("ha@familyhug.vn"))
        XCTAssertNil(AuthRules.identifier("0901234567"))
        XCTAssertNotNil(AuthRules.identifier("090123"))
        XCTAssertNotNil(AuthRules.identifier("ha@familyhug"))
        XCTAssertNotNil(AuthRules.password("1234567"))
        XCTAssertNil(AuthRules.password("12345678"))
        XCTAssertNotNil(SetupRules.familyName("a"))
        XCTAssertNotNil(SetupRules.familyName(String(repeating: "a", count: 41)))
        XCTAssertEqual(SetupRules.normalizeCode(" nguyen-24 "), "NGUYEN24")
    }

    func testLoginSetsSessionPerRole() async {
        let cases: [(String, UserRole)] = [("ha@", .admin), ("cham@", .caregiver), ("giamho@", .guardian), ("xem@", .viewer), ("ba@", .member)]
        for (p, role) in cases {
            let a = auth(), s = session()
            let ok = await a.login(" \(p.uppercased())familyhug.vn ", "familyhug", session: s)
            XCTAssertTrue(ok); XCTAssertTrue(s.signedIn); XCTAssertTrue(s.hasFamily); XCTAssertEqual(s.role, role)
        }
    }

    func testLoginErrors() async {
        let a = auth(), s = session()
        var ok = await a.login("nobody@familyhug.vn", "familyhug", session: s)
        XCTAssertFalse(ok); XCTAssertTrue(a.error!.hasPrefix("Không tìm thấy")); XCTAssertFalse(s.signedIn)
        ok = await a.login("ha@familyhug.vn", "wrong", session: s)
        XCTAssertFalse(ok); XCTAssertTrue(a.error!.hasPrefix("Sai mật khẩu")); XCTAssertFalse(s.signedIn)
    }

    func testRepeatTapIsIgnoredWhileBusy() async {
        let a = AuthStore(); a.seedDemo(); a.latency = .milliseconds(100); let s = session()
        async let first = a.login("ha@familyhug.vn", "familyhug", session: s)
        try? await Task.sleep(for: .milliseconds(20))
        let second = await a.login("ha@familyhug.vn", "familyhug", session: s)
        XCTAssertFalse(second)
        let f = await first
        XCTAssertTrue(f)
    }

    func testRegisterHasNoFamilyAndRejectsDuplicates() async {
        let a = auth(), s = session()
        let ok = await a.register(name: "Lan", id: "lan@x.vn", password: "12345678", session: s)
        XCTAssertTrue(ok); XCTAssertTrue(s.signedIn); XCTAssertFalse(s.hasFamily)
        let dup = await a.register(name: "Lan", id: "LAN@x.vn", password: "12345678", session: session())
        XCTAssertFalse(dup); XCTAssertEqual(a.error, "Tài khoản này đã tồn tại. Hãy đăng nhập.")
    }

    func testResetAnswersTheSameForEveryAccount() async {
        let a = auth()
        let known = await a.reset("ha@familyhug.vn"), unknown = await a.reset("zzz@nowhere.vn")
        XCTAssertTrue(known); XCTAssertTrue(unknown); XCTAssertNil(a.error)
    }

    func testPairCodeSignsInOnceOnly() {
        let a = auth(), s = session()
        XCTAssertEqual(try? a.peekCode("111111").get(), nil)
        XCTAssertEqual(a.signIn(code: "111111", session: s)?.message, PairFailure.expired.message)
        XCTAssertNil(a.signIn(code: "123456", session: s))
        XCTAssertTrue(s.signedIn); XCTAssertEqual(s.role, .member)
        XCTAssertEqual(a.signIn(code: "123456", session: s)?.message, PairFailure.used.message)
        XCTAssertEqual(a.signIn(code: "999999", session: s)?.message, PairFailure.notFound.message)
    }

    func testJoinCodes() async {
        let st = setup()
        var ok = await st.lookup("nguyen 24")
        XCTAssertTrue(ok); XCTAssertEqual(st.preview?.name, "Gia đình Nguyễn"); XCTAssertTrue(st.joining)
        ok = await st.lookup("HETHAN01")
        XCTAssertFalse(ok); XCTAssertNil(st.preview); XCTAssertTrue(st.error!.contains("hết hạn"))
        ok = await st.lookup("ZZZ")
        XCTAssertFalse(ok); XCTAssertTrue(st.error!.hasPrefix("Mã không đúng"))
    }

    func testCreateInviteRevokeRenewAndFinish() async {
        let st = setup(); let s = session(); s.hasFamily = false
        let ok = await st.create("  Gia đình Lan ")
        XCTAssertTrue(ok); XCTAssertEqual(st.invite?.familyName, "Gia đình Lan"); XCTAssertFalse(st.joining)
        let code = st.invite!.code
        XCTAssertTrue(code.hasPrefix("HUG"))
        st.revoke(); XCTAssertTrue(st.isDead(st.invite!))
        let gone = await st.lookup(code)
        XCTAssertFalse(gone)
        st.renew(); XCTAssertFalse(st.isDead(st.invite!))
        let back = await st.lookup(code)
        XCTAssertTrue(back)
        st.joining = false
        st.finish(name: " Lan ", style: .senior, session: s)
        XCTAssertTrue(s.hasFamily); XCTAssertEqual(s.role, .admin); XCTAssertEqual(s.displayName, "Lan"); XCTAssertEqual(s.style, .senior)
    }

    func testJoiningMakesMember() {
        let st = setup(); st.joining = true; let s = session()
        st.finish(name: "Bin", style: .kids, session: s)
        XCTAssertEqual(s.role, .member); XCTAssertTrue(s.hasFamily)
    }
}

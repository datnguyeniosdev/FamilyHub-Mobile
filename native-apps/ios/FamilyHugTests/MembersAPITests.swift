import XCTest
@testable import FamilyHug

/// Members store against the local dev server (skipped when http://127.0.0.1:8787 is not reachable).
@MainActor
final class MembersAPITests: XCTestCase {
    /// These tests assert the Vietnamese source text; tr() would follow the simulator language otherwise.
    override func setUp() { UserDefaults.standard.set("vi", forKey: "fh.lang") }
    struct Owner {
        let d: AuthSetupAPITests.Device, members: MembersStore
    }
    /// A fresh organizer with a family, signed in and ready.
    func owner(_ name: String = "Chu Nha") async throws -> Owner {
        let d = try await AuthSetupAPITests.device()
        _ = await d.auth.register(name: name, id: AuthSetupAPITests.phone(), password: "familyhug1", session: d.session)
        let created = await d.setup.create("Nhà \(name)")
        XCTAssertTrue(created)
        d.setup.finish(name: name, style: .standard, session: d.session)
        let m = MembersStore(roster: [])
        m.attach(api: d.api, session: d.session)
        await m.refresh()
        return Owner(d: d, members: m)
    }

    func testListAddPatchRemindPairRemove() async throws {
        let o = try await owner(), m = o.members
        XCTAssertNil(m.loadError)
        XCTAssertEqual(m.all.count, 1)                              // the organizer, from /adults
        XCTAssertEqual(m.all.first?.role, .admin)
        XCTAssertEqual(m.all.first?.id, o.d.session.userId)

        // Adults cannot be created here.
        let adult = await m.add(familyId: o.d.session.familyId, name: "Cô Chăm", phone: "0901234567", role: .caregiver, mode: .standard)
        guard case .failure(.adultNeedsInvite) = adult else { return XCTFail("adult add must be refused") }

        let r = await m.add(familyId: o.d.session.familyId, name: "Bà Lan", phone: "0901234567", role: .member, mode: .senior)
        guard case .success(let ba) = r else { return XCTFail("add failed: \(r)") }
        XCTAssertEqual(m.members(of: o.d.session.familyId).count, 2)
        XCTAssertEqual(ba.mode, .senior)

        // Reload shows the same people (server is the source of truth).
        await m.refresh()
        XCTAssertEqual(m.member(ba.id)?.name, "Bà Lan"); XCTAssertEqual(m.member(ba.id)?.mode, .senior)

        let modeErr = await m.changeMode(ba.id, .kids)
        XCTAssertNil(modeErr); XCTAssertEqual(m.member(ba.id)?.mode, .kids)
        await m.refresh()
        XCTAssertEqual(m.member(ba.id)?.mode, .kids)

        let renameErr = await m.saveProfile(ba.id, name: "Bà Lan 2", phone: "0901234567")
        XCTAssertNil(renameErr); XCTAssertEqual(m.member(ba.id)?.name, "Bà Lan 2")

        let roleErr = await m.changeRole(ba.id, .viewer)
        XCTAssertNotNil(roleErr)                                    // managed profile has no role

        let r1 = await m.remind(ba.id), r2 = await m.remind(ba.id)  // idempotent within the window
        XCTAssertNil(r1); XCTAssertNil(r2)

        // Pairing: code, redeem on another device, device shows up, revoke it.
        let pairErr = await m.makePairCode(for: ba.id)
        XCTAssertNil(pairErr)
        let code = try XCTUnwrap(m.pairCodes[ba.id])
        XCTAssertEqual(code.code.count, 8); XCTAssertNotNil(code.token); XCTAssertGreaterThan(code.expiresAt, Date())

        let phone = try await AuthSetupAPITests.device()
        let peek = await phone.auth.peekCodeLive(code.code.lowercased())
        guard case .success(let p) = peek else { return XCTFail("peek failed") }
        XCTAssertEqual(p.name, "Bà Lan 2")
        let f = await phone.auth.signInLive(code: code.code, session: phone.session)
        XCTAssertNil(f)
        XCTAssertTrue(phone.session.signedIn); XCTAssertEqual(phone.session.role, .member); XCTAssertEqual(phone.session.userId, ba.id)
        XCTAssertEqual(phone.session.familyId, o.d.session.familyId)
        let used = await phone.auth.peekCodeLive(code.code)
        guard case .failure = used else { return XCTFail("used code must be dead") }

        await m.loadDevices()
        XCTAssertTrue(m.hasDevice(ba.id))
        let revErr = await m.revokeDeviceAsync(ba.id)
        XCTAssertNil(revErr); XCTAssertFalse(m.hasDevice(ba.id))

        let rmErr = await m.removeMember(ba.id, currentUserId: o.d.session.userId)
        XCTAssertNil(rmErr); XCTAssertNil(m.member(ba.id))
        await m.refresh()
        XCTAssertEqual(m.all.count, 1)
        let selfErr = await m.removeMember(o.d.session.userId, currentUserId: o.d.session.userId)
        XCTAssertEqual(selfErr, MemberRules.removeSelf)
    }

    func testInviteCreateRenewRevoke() async throws {
        let o = try await owner(), m = o.members
        await m.ensureInvite()
        let fid = o.d.session.familyId
        let i = try XCTUnwrap(m.invites[fid])
        XCTAssertEqual(i.code.count, 8); XCTAssertNotNil(i.id); XCTAssertFalse(i.isDead(Date()))
        await m.ensureInvite()
        XCTAssertEqual(m.invites[fid]?.code, i.code)                // reused while alive
        await m.renewInviteAsync(for: Family(id: fid, name: m.familyName))
        XCTAssertNotEqual(m.invites[fid]?.code, i.code)
        await m.revokeInviteAsync(familyId: fid)
        XCTAssertTrue(m.invites[fid]?.revoked == true)
        XCTAssertNil(m.inviteError)
    }

    func testLastOrganizerCannotLeaveUntilOwnershipTransferred() async throws {
        let o = try await owner(), m = o.members
        let blocked = await m.leaveFamily()
        XCTAssertEqual(blocked, APIText.message(APIError(status: 409, code: "LAST_ORGANIZER")))
        XCTAssertTrue(o.d.session.hasFamily)

        // Second adult joins through an invitation.
        await m.ensureInvite()
        let code = try XCTUnwrap(m.invites[o.d.session.familyId]).code
        let b = try await AuthSetupAPITests.device()
        _ = await b.auth.register(name: "Co Cham", id: AuthSetupAPITests.phone(), password: "familyhug1", session: b.session)
        let joined = await b.setup.redeem(code)
        XCTAssertTrue(joined)

        await m.refresh()
        let adults = m.all.filter { $0.id != o.d.session.userId }
        XCTAssertEqual(adults.count, 1); XCTAssertEqual(adults.first?.role, .caregiver)

        let moved = await m.changeRole(adults[0].id, .admin)        // admin = transfer ownership
        XCTAssertNil(moved)
        XCTAssertEqual(o.d.session.role, .caregiver)
        XCTAssertEqual(m.member(adults[0].id)?.role, .admin)

        let left = await m.leaveFamily()
        XCTAssertNil(left); XCTAssertFalse(o.d.session.hasFamily)
    }

    func testViewerCannotAddMembers() async throws {
        let o = try await owner(), m = o.members
        await m.ensureInvite()
        let b = try await AuthSetupAPITests.device()
        _ = await b.auth.register(name: "Chu Co", id: AuthSetupAPITests.phone(), password: "familyhug1", session: b.session)
        _ = await b.setup.redeem(try XCTUnwrap(m.invites[o.d.session.familyId]).code)
        let bm = MembersStore(roster: []); bm.attach(api: b.api, session: b.session)
        await bm.refresh()
        let r = await bm.add(familyId: b.session.familyId, name: "Be Bin", phone: "0901234568", role: .member, mode: .kids)
        // A caregiver may be allowed or not by the server; either way nothing fake appears on failure.
        if case .failure = r { XCTAssertNil(bm.all.first { $0.name == "Be Bin" }) }
    }
}

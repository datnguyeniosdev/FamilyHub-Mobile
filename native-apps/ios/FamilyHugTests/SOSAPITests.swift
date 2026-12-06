import XCTest
@testable import FamilyHug

final class SOSAPITests: XCTestCase {
    override func setUp() { UserDefaults.standard.set("vi", forKey: "fh.lang") }   // these tests assert Vietnamese copy
    func testSendIsOneRequestWithFreshUUIDAndFailureIsNeverRetried() async throws {
        let api = StubURLProtocol.client()
        StubURLProtocol.handler = { _ in throw URLError(.timedOut) }
        let sos = SOSAPI(api: api)
        do { _ = try await sos.send(); XCTFail("must fail, not queue") } catch { XCTAssertTrue(error is NetworkError) }
        XCTAssertEqual(StubURLProtocol.seen.count, 1)           // no replay
        XCTAssertNil(StubURLProtocol.seen[0].value(forHTTPHeaderField: "Idempotency-Key"))
        let body = try JSONSerialization.jsonObject(with: StubURLProtocol.seen[0].bodyData) as! JSON
        XCTAssertNotNil(UUID(uuidString: body["client_event_id"] as! String))
        XCTAssertNotEqual(SOSAPI.uuid(), SOSAPI.uuid())
    }

    func testStatusLabelsAreHonest() {
        XCTAssertEqual(APISosStatus(state: .active).label, "Đã gửi cho người thân")
        XCTAssertEqual(APISosStatus(state: .active, attempt: 2).label, "Đã gửi lần 2, chưa ai nhận tin")
        XCTAssertEqual(APISosStatus(state: .active, tier: 2).label, "Đã báo người hỗ trợ gần")
        let u = APISosStatus(state: .active, unanswered: true)
        XCTAssertTrue(u.suggestCall); XCTAssertTrue(u.label.contains("115"))
        XCTAssertEqual(APISosStatus(state: .acknowledged).label, "Có người đã nhận tin")
        XCTAssertFalse(APISosStatus(state: .resolved).open)
    }

    func testPolicyAndConsentRequests() async throws {
        let api = StubURLProtocol.client()
        let fid = "22222222-2222-4222-8222-222222222222"
        StubURLProtocol.handler = { req in
            switch (req.httpMethod!, req.url!.path) {
            case ("GET", "/v1/families"): return (200, ["families": [["id": fid]]])
            case ("PUT", _): return (200, ["interval_seconds": 300, "escalate_to_nearby": true, "location_label": "12 Lê Lợi", "consented_member_ids": ["m1"]])
            default: return (204, nil)
            }
        }
        let sos = SOSAPI(api: api)
        let p = try await sos.setPolicy(APISosPolicy(intervalSeconds: 300, escalateToNearby: true, locationLabel: "12 Lê Lợi"))
        XCTAssertEqual(p.consentedMemberIds, ["m1"])
        try await sos.setConsent(memberId: "m1", agreed: true)
        try await sos.setConsent(memberId: "m1", agreed: false)
        let paths = StubURLProtocol.seen.map { "\($0.httpMethod!) \($0.url!.path)" }
        XCTAssertEqual(paths, ["GET /v1/families", "PUT /v1/families/\(fid)/emergency-policy",
                               "POST /v1/families/\(fid)/members/m1/sos-consent", "DELETE /v1/families/\(fid)/members/m1/sos-consent"])
        XCTAssertEqual((try JSONSerialization.jsonObject(with: StubURLProtocol.seen[2].bodyData) as! JSON)["notice_version"] as? String, sosNoticeVersion)
    }

    func testLivePolicyContactsAndRequestLifecycle() async throws {
        let a = try await CheckInLive.adult()
        let sos = SOSAPI(api: a.api)
        let p0 = try await sos.policy()
        XCTAssertFalse(p0.escalateToNearby)                      // off by default
        let p1 = try await sos.setPolicy(APISosPolicy(intervalSeconds: 300, escalateToNearby: false, locationLabel: "12 Lê Lợi"))
        XCTAssertEqual(p1.intervalSeconds, 300); XCTAssertEqual(p1.locationLabel, "12 Lê Lợi")

        let c = try await sos.addContact(name: "Cô Lan")
        XCTAssertEqual(c.status, "invited"); XCTAssertNotNil(c.code)
        let list = try await sos.contacts()
        XCTAssertEqual(list.map(\.name), ["Cô Lan"])
        try await sos.revokeContact(c.id)
        let empty = try await sos.contacts()
        XCTAssertTrue(empty.isEmpty)

        // A member asks for help; an adult acknowledges and resolves.
        let m = try await CheckInLive.member(a)
        let msos = SOSAPI(api: m.api)
        let ev = SOSAPI.uuid()
        let r1 = try await msos.send(clientEventId: ev)
        let r2 = try await msos.send()                           // collapses onto the open request
        XCTAssertEqual(r1.id, r2.id)
        let st = try await msos.status(r1.id)
        XCTAssertEqual(st.state, .active)
        try await sos.acknowledge(r1.id)
        let acked = try await sos.status(r1.id)
        XCTAssertEqual(acked.state, .acknowledged)
        try await sos.resolve(r1.id)
        let done = try await msos.status(r1.id)
        XCTAssertFalse(done.open)
    }
}

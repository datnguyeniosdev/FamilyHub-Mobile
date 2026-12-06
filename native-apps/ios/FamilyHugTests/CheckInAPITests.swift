import XCTest
@testable import FamilyHug

/// Canned HTTP for unit tests: `handler` gets each request and returns (status, json) or throws a URLError.
final class StubURLProtocol: URLProtocol {
    nonisolated(unsafe) static var handler: ((URLRequest) throws -> (Int, Any?))?
    nonisolated(unsafe) static var seen: [URLRequest] = []
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.seen.append(request)
        do {
            let (status, body) = try Self.handler!(request)
            let data = body.flatMap { try? JSONSerialization.data(withJSONObject: $0) } ?? Data()
            client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch { client?.urlProtocol(self, didFailWithError: error) }
    }
    override func stopLoading() {}

    static func client() -> APIClient {
        let c = URLSessionConfiguration.ephemeral
        c.protocolClasses = [StubURLProtocol.self]
        let t = MemoryTokenStore(); t.save(access: "a", refresh: "r")
        seen = []
        return APIClient(base: URL(string: "http://stub.test")!, tokens: t, session: URLSession(configuration: c))
    }
    static func error(_ code: String, _ status: Int) -> (Int, Any?) { (status, ["error": ["code": code, "message": "x", "request_id": "r"]]) }
}

/// A random adult with one family, against the live dev server. Skips when the server is not reachable.
enum CheckInLive {
    static func adult(password: String = "familyhug1") async throws -> (api: APIClient, phone: String, familyId: String) {
        let c = APIClient(tokens: MemoryTokenStore())
        do { _ = try await c.get("/health/live", auth: false) } catch { throw XCTSkip("dev server not reachable at \(APIConfig.baseURL)") }
        let phone = "0" + String(Int.random(in: 100_000_000...999_999_999))
        let reg = try await c.post("/auth/register", body: ["identifier": phone, "password": password, "display_name": "Live Adult"], auth: false)
        let t = (reg?["tokens"] as? JSON) ?? reg ?? [:]
        c.tokens.save(access: t["access_token"] as! String, refresh: t["refresh_token"] as! String)
        let fam = try await c.post("/families", body: ["name": "Live Family"])
        return (c, phone, fam?["id"] as! String)
    }

    /// A paired member with a daily check-in that opens in about a minute. Returns the member's own client and the routine's member id.
    static func member(_ a: (api: APIClient, phone: String, familyId: String)) async throws -> (api: APIClient, memberId: String) {
        let m = try await a.api.post("/families/\(a.familyId)/members", body: ["display_name": "Bà Live", "timezone": "UTC", "language": "vi", "theme": "senior"])
        let mid = m?["id"] as! String
        let inv = try await a.api.post("/families/\(a.familyId)/members/\(mid)/pairing", body: [:])
        let paired = try await APIClient(tokens: MemoryTokenStore()).post("/pairing/redeem", body: ["code": inv?["manual_code"] as! String, "platform": "ios", "notice_version": "2026-12"], auth: false)
        let mc = APIClient(tokens: MemoryTokenStore())
        mc.tokens.save(access: paired?["access_token"] as! String, refresh: paired?["refresh_token"] as! String)
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
        let due = Date().addingTimeInterval(60)   // opens in about a minute (server clock)
        let hm = cal.dateComponents([.hour, .minute], from: due)
        let ymd = cal.dateComponents([.year, .month, .day], from: due)
        _ = try await a.api.post("/families/\(a.familyId)/routines", body: [
            "member_id": mid, "type": "daily_checkin", "local_time": String(format: "%02d:%02d", hm.hour!, hm.minute!), "timezone": "UTC",
            "repeat_days": [1, 2, 3, 4, 5, 6, 7], "start_date": String(format: "%04d-%02d-%02d", ymd.year!, ymd.month!, ymd.day!),
            "grace_minutes": 30, "expire_minutes": 600])
        return (mc, mid)
    }
}

final class CheckInAPITests: XCTestCase {
    private func repo(_ api: APIClient) -> (HTTPCheckInRepository, ConfirmationOutbox) {
        let box = ConfirmationOutbox(defaults: UserDefaults(suiteName: "t-" + UUID().uuidString)!)
        return (HTTPCheckInRepository(api: api, outbox: box), box)
    }
    private let occ = "11111111-1111-4111-8111-111111111111"
    private func occurrence(_ state: String, at: String? = nil) -> JSON {
        ["id": occ, "type": "medication", "state": state, "scheduled_at": "2026-12-06T08:00:00Z", "confirmed_at": at as Any, "recipients": ["Mẹ Hà"]]
    }

    func testConfirmSendsStableIdempotencyKeyAndReturnsServerTime() async throws {
        let api = StubURLProtocol.client()
        StubURLProtocol.handler = { _ in (200, ["checkin_id": "c", "occurrence_id": self.occ, "state": "confirmed", "accepted_at": "2026-12-06T08:01:02.500Z", "duplicate": false]) }
        let (r, box) = repo(api)
        let at = try await r.confirm(occ)
        XCTAssertEqual(at, APIDate.parse("2026-12-06T08:01:02Z")!.addingTimeInterval(0.5))
        let req = StubURLProtocol.seen[0]
        XCTAssertEqual(req.url?.path, "/v1/member/checkins")
        XCTAssertEqual(req.value(forHTTPHeaderField: "Idempotency-Key"), occ)
        let body = try JSONSerialization.jsonObject(with: req.bodyData) as! JSON
        XCTAssertEqual(body["client_event_id"] as? String, occ)
        XCTAssertEqual(body["source"] as? String, "app")
        XCTAssertTrue(box.all().isEmpty)
    }

    func testTimeoutThenServerAlreadyHasItIsConfirmedNotQueued() async throws {
        let api = StubURLProtocol.client()
        StubURLProtocol.handler = { req in
            if req.httpMethod == "POST" { throw URLError(.timedOut) }
            return (200, self.occurrence("confirmed", at: "2026-12-06T08:01:00Z"))
        }
        let (r, box) = repo(api)
        let at = try await r.confirm(occ)
        XCTAssertEqual(at, APIDate.parse("2026-12-06T08:01:00Z"))
        XCTAssertTrue(box.all().isEmpty)
    }

    func testOfflineIsQueuedNeverSuccessAndSyncDeliversWithSameKey() async throws {
        let api = StubURLProtocol.client()
        StubURLProtocol.handler = { _ in throw URLError(.notConnectedToInternet) }
        let (r, box) = repo(api)
        do { _ = try await r.confirm(occ); XCTFail("must not report success") } catch { XCTAssertEqual(error as? RepositoryError, .offline) }
        XCTAssertEqual(box.all(), [occ])

        StubURLProtocol.seen = []
        StubURLProtocol.handler = { _ in (200, ["checkin_id": "c", "occurrence_id": self.occ, "state": "late_confirmed", "accepted_at": "2026-12-06T09:00:00Z", "duplicate": false]) }
        let sent = await r.syncOutbox()
        XCTAssertEqual(sent, 1)
        XCTAssertTrue(box.all().isEmpty)
        XCTAssertEqual(StubURLProtocol.seen.first?.value(forHTTPHeaderField: "Idempotency-Key"), occ)
    }

    func testExpiredAndNotDueMapAndExpiredLeavesOutbox() async throws {
        let api = StubURLProtocol.client()
        let (r, box) = repo(api)
        StubURLProtocol.handler = { _ in StubURLProtocol.error("OCCURRENCE_EXPIRED", 422) }
        do { _ = try await r.confirm(occ); XCTFail() } catch { XCTAssertEqual(error as? RepositoryError, .expired) }
        StubURLProtocol.handler = { _ in StubURLProtocol.error("OCCURRENCE_NOT_DUE", 422) }
        do { _ = try await r.confirm(occ); XCTFail() } catch { XCTAssertEqual(error as? RepositoryError, .notDue) }
        box.add(occ)
        StubURLProtocol.handler = { _ in StubURLProtocol.error("OCCURRENCE_CLOSED", 422) }
        _ = await r.syncOutbox()
        XCTAssertTrue(box.all().isEmpty)
    }

    func testServerErrorIsNotQueued() async throws {
        let api = StubURLProtocol.client()
        StubURLProtocol.handler = { _ in StubURLProtocol.error("INTERNAL", 500) }
        let (r, box) = repo(api)
        do { _ = try await r.confirm(occ); XCTFail() } catch { XCTAssertEqual((error as? APIError)?.code, "INTERNAL") }
        XCTAssertTrue(box.all().isEmpty)
    }

    func testFetchMapsStatesAndKinds() async throws {
        let api = StubURLProtocol.client()
        let (r, _) = repo(api)
        for (state, want) in [("scheduled", OccurrenceStatus.notDue), ("pending", .pending), ("overdue", .pending), ("confirmed", .confirmed),
                              ("late_confirmed", .confirmed), ("expired", .expired), ("skipped", .cancelled)] {
            StubURLProtocol.handler = { _ in (200, self.occurrence(state, at: state.contains("confirmed") ? "2026-12-06T08:01:00Z" : nil)) }
            let o = try await r.fetch(occ)
            XCTAssertEqual(o.status, want, state)
            XCTAssertEqual(o.actionLabel, "Đã uống thuốc")
            XCTAssertEqual(o.recipients, ["Mẹ Hà"])
        }
        StubURLProtocol.handler = { _ in (200, ["id": self.occ, "type": "custom", "title": "Tưới cây chưa?", "state": "pending", "scheduled_at": "2026-12-06T08:00:00Z"]) }
        let o = try await r.fetch(occ)
        XCTAssertEqual(o.question, "Tưới cây chưa?")
    }

    func testViewModelShowsQueuedWhenOffline() async throws {
        let api = StubURLProtocol.client()
        StubURLProtocol.handler = { req in
            if req.httpMethod == "GET" && req.url!.path.hasSuffix("/\(self.occ)") { return (200, self.occurrence("pending")) }
            throw URLError(.notConnectedToInternet)
        }
        let (r, _) = repo(api)
        let m = await CheckInViewModel(id: occ, repo: r)
        await m.load(); await m.confirm()
        let state = await m.state
        XCTAssertEqual(state, .queued)
    }

    func testLiveMemberCheckInIsIdempotent() async throws {
        let a = try await CheckInLive.adult()
        let m = try await CheckInLive.member(a)
        let (r, _) = repo(m.api)
        guard let id = try await r.nextOccurrenceId() else { throw XCTSkip("server produced no occurrence for the routine yet") }
        let early = try await r.fetch(id)
        XCTAssertEqual(early.status, .notDue)
        XCTAssertEqual(early.actionLabel, "Tôi vẫn khỏe")
        do { _ = try await r.confirm(id); XCTFail("not due yet") } catch { XCTAssertEqual(error as? RepositoryError, .notDue) }
        // wait for the server-side window to open (no device clock involved)
        var o = early
        for _ in 0..<30 where o.status != .pending { try await Task.sleep(for: .seconds(5)); o = try await r.fetch(id) }
        XCTAssertEqual(o.status, .pending)
        let t1 = try await r.confirm(id)
        let t2 = try await r.confirm(id)            // replay with the same key: same stored result
        XCTAssertEqual(t1, t2)
        let after = try await r.fetch(id)
        XCTAssertEqual(after.status, .confirmed)
        XCTAssertNotNil(after.confirmedAt)
    }
}

extension URLRequest {
    /// URLProtocol delivers the body as a stream.
    var bodyData: Data {
        if let httpBody { return httpBody }
        guard let s = httpBodyStream else { return Data() }
        s.open(); defer { s.close() }
        var d = Data(); var buf = [UInt8](repeating: 0, count: 1024)
        while s.hasBytesAvailable { let n = s.read(&buf, maxLength: 1024); if n <= 0 { break }; d.append(buf, count: n) }
        return d
    }
}

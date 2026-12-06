import Foundation

/// Version of the notice shown when someone agrees to the "nearby helper" arrangement. Recorded by the server.
let sosNoticeVersion = "2026-12"

struct APISosReceipt: Equatable { let id: String; let createdAt: Date }

/// State of an emergency request, as the server reports it (`active` until someone answers).
enum SosState: String, Equatable {
    case active, acknowledged, resolved, cancelled
    /// Still needs attention: waiting for, or just received by, a relative.
    var isOpen: Bool { self == .active || self == .acknowledged }
    /// Closed by someone: nothing more to do on this request.
    var isClosed: Bool { self == .resolved || self == .cancelled }
}

/// Where an SOS request stands, as the server reports it. Accepted by the server != delivered != read (BR-05).
struct APISosStatus: Equatable {
    var state: SosState
    var tier = 1                 // 1 family, 2 nearby helpers
    var attempt = 1
    var unanswered = false
    var open: Bool { state.isOpen }
    /// Show "call directly / 115" (the user taps it; the app never dials by itself).
    var suggestCall: Bool { unanswered && state == .active }
    var label: String {
        switch state {
        case .acknowledged: return tr("error_someone_received_it")
        case .cancelled: return tr("error_cancelled")
        case .resolved: return tr("error_handled")
        default: break
        }
        if unanswered { return tr("error_nobody_has_received_it") }
        if tier == 2 { return tr("error_nearby_helpers_alerted") }
        switch attempt { case 1: return tr("error_sent_to_your_relatives"); case 2: return tr("error_sent_2nd_time_nobody"); default: return tr("error_sent_3rd_time_nobody") }
    }
}

struct APISosPolicy: Equatable {
    var intervalSeconds: Int
    var escalateToNearby: Bool
    var locationLabel: String?
    var consentedMemberIds: [String] = []
}

struct APISosContact: Identifiable, Equatable {
    let id: String
    let name: String
    let status: String           // invited | accepted
    var code: String? = nil      // one-time code, only right after creation
    var accepted: Bool { status == "accepted" }
}

struct APIHelperInfo: Equatable { let requestId: String; let memberName: String; let state: SosState; let locationLabel: String? }

/// First family of the signed-in user. The server needs real ids; cached after the first answer (call `reset()` on sign-out).
actor SOSFamilyResolver {
    private let api: APIClient
    private var first: String?
    init(api: APIClient) { self.api = api }
    func resolve() async throws -> String {
        if let first { return first }
        let r = try await api.get("/families")
        guard let id = APIClient.items(r, key: "families").first?["id"] as? String else { throw APIError(status: 404, kind: .notFound) }
        first = id; return id
    }
    func reset() { first = nil }
}

/// Emergency requests, policy, consent and nearby helpers. Nothing here queues or replays an SOS: a failed send is
/// shown as failed and the person is told to call directly.
struct SOSAPI {
    let api: APIClient
    let family: SOSFamilyResolver
    init(api: APIClient) { self.api = api; family = SOSFamilyResolver(api: api) }

    static func uuid() -> String { UUID().uuidString.lowercased() }

    // MARK: Requests

    /// One tap = one request with a fresh client_event_id; the server collapses repeats onto the member's open request.
    func send(clientEventId: String = SOSAPI.uuid()) async throws -> APISosReceipt {
        let r = try await api.post("/emergency/requests", body: ["client_event_id": clientEventId])
        guard let id = r?["id"] as? String, let at = APIDate.parse(r?["created_at"] as? String) else { throw APIError(status: 200, kind: .badResponse) }
        return APISosReceipt(id: id, createdAt: at)
    }

    func status(_ requestId: String) async throws -> APISosStatus {
        let j = try await api.get("/emergency/requests/\(requestId)")
        guard let state = (j?["state"] as? String).flatMap(SosState.init(rawValue:)) else { throw APIError(status: 200, kind: .badResponse) }
        return APISosStatus(state: state, tier: j?["tier"] as? Int ?? 1, attempt: j?["attempt"] as? Int ?? 1, unanswered: j?["unanswered_at"] is String)
    }

    /// "Tôi đã nhận tin": organizer or caregiver. Stops further alerts.
    func acknowledge(_ id: String) async throws { try await api.post("/emergency/requests/\(id)/acknowledge") }
    func resolve(_ id: String) async throws { try await api.post("/emergency/requests/\(id)/resolve") }
    func cancel(_ id: String) async throws { try await api.post("/emergency/requests/\(id)/cancel") }

    /// After opening an alert: who needs help and where (the push itself carries no personal data).
    func helperInfo(_ id: String) async throws -> APIHelperInfo {
        let j = try await api.get("/emergency/requests/\(id)/helper-info")
        guard let rid = j?["request_id"] as? String, let n = j?["member_name"] as? String, let s = (j?["state"] as? String).flatMap(SosState.init(rawValue:)) else { throw APIError(status: 200, kind: .badResponse) }
        return APIHelperInfo(requestId: rid, memberName: n, state: s, locationLabel: j?["location_label"] as? String)
    }

    // MARK: Policy and consent

    func policy() async throws -> APISosPolicy {
        let fid = try await family.resolve()
        return try Self.policy(try await api.get("/families/\(fid)/emergency-policy"))
    }

    func setPolicy(_ p: APISosPolicy) async throws -> APISosPolicy {
        let fid = try await family.resolve()
        let body: JSON = ["interval_seconds": p.intervalSeconds, "escalate_to_nearby": p.escalateToNearby,
                          "location_label": p.locationLabel.map { $0 as Any } ?? NSNull()]
        return try Self.policy(try await api.request("PUT", "/families/\(fid)/emergency-policy", body: body))
    }

    func setConsent(memberId: String, agreed: Bool) async throws {
        let fid = try await family.resolve()
        let path = "/families/\(fid)/members/\(memberId)/sos-consent"
        if agreed { try await api.post(path, body: ["notice_version": sosNoticeVersion]) } else { try await api.delete(path) }
    }

    static func policy(_ j: JSON?) throws -> APISosPolicy {
        guard let j, let i = j["interval_seconds"] as? Int, let e = j["escalate_to_nearby"] as? Bool else { throw APIError(status: 200, kind: .badResponse) }
        return APISosPolicy(intervalSeconds: i, escalateToNearby: e, locationLabel: j["location_label"] as? String,
                            consentedMemberIds: (j["consented_member_ids"] as? [String]) ?? [])
    }

    // MARK: Nearby helpers

    func addContact(name: String) async throws -> APISosContact {
        let fid = try await family.resolve()
        let j = try await api.post("/families/\(fid)/emergency-contacts", body: ["display_name": name.trimmingCharacters(in: .whitespaces)])
        guard let id = j?["id"] as? String, let n = j?["display_name"] as? String, let s = j?["status"] as? String else { throw APIError(status: 200, kind: .badResponse) }
        return APISosContact(id: id, name: n, status: s, code: j?["code"] as? String)
    }

    func contacts() async throws -> [APISosContact] {
        let fid = try await family.resolve()
        let r = try await api.get("/families/\(fid)/emergency-contacts")
        return APIClient.items(r, key: "contacts").compactMap {
            guard let id = $0["id"] as? String, let n = $0["display_name"] as? String, let s = $0["status"] as? String else { return nil }
            return APISosContact(id: id, name: n, status: s)
        }
    }

    func revokeContact(_ id: String) async throws { try await api.delete("/emergency-contacts/\(id)") }

    /// The helper (a signed-in adult) accepts the role with the code the organizer gave them.
    func acceptRole(code: String) async throws {
        try await api.post("/emergency-contacts/redeem", body: ["code": code.trimmingCharacters(in: .whitespaces).uppercased(), "notice_version": sosNoticeVersion])
    }
}

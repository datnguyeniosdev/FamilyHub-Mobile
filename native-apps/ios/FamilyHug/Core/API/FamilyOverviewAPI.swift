import Foundation

/// Honest load state for a screen that reads from the server. Never pretend: offline and failed say so.
enum SrvState: Equatable {
    case idle, loading, ready, offline, failed(String)

    init(_ e: Error) {
        if e is NetworkError { self = .offline }
        else if let a = e as? APIError { self = .failed(a.code) }
        else { self = .failed("UNKNOWN") }
    }
    /// Vietnamese text for the banner. nil when there is nothing to say.
    var message: String? {
        switch self {
        case .idle, .ready: nil
        case .loading: tr("error_loading")
        case .offline: tr("error_could_not_reach_server")
        case .failed(let code): Self.text(code)
        }
    }
    static func text(_ code: String) -> String {
        // Bare HTTP statuses (no body from the server) map to the same codes.
        let kind = APICode(rawValue: code) ?? ["HTTP_401": .unauthorized, "HTTP_403": .forbidden, "HTTP_404": .notFound][code]
        return switch kind {
        case .unauthorized: tr("your_session_has_expired")
        case .forbidden: tr("you_do_not_have_permission")
        case .notFound: tr("error_not_found_it_may")
        case .validationFailed: tr("information_is_not_valid")
        case .rateLimited: tr("too_fast_try_again")
        default: tr("error_server_error_value_please", code)
        }
    }
    var isOffline: Bool { self == .offline }
}

/// Server timestamps arrive as ISO 8601 with an offset ("2026-12-06T16:00:00+07:00"), with or without fractions.
enum SrvDate {
    static func parse(_ s: String?) -> Date? {
        guard let s else { return nil }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: s)
    }
    static func string(_ d: Date) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        f.timeZone = TimeZone(identifier: "UTC")
        return f.string(from: d)
    }
}

/// The app's selected family starts as a demo slug ("nguyen"). Against the server only real ids are valid, so a
/// non-UUID means "the user's first family" (mirrors Flutter `FamilyResolver`).
enum SrvFamily {
    static func resolve(_ api: APIClient, _ selected: String) async throws -> String {
        if UUID(uuidString: selected) != nil { return selected }
        let j = try await api.get("/families")
        guard let first = APIClient.items(j, key: "families").first, let id = first["id"] as? String else {
            throw APIError(status: 404, kind: .notFound)
        }
        return id
    }

    /// Everyone in the family with phone numbers (`GET /families/{fid}/members`).
    static func members(_ api: APIClient, _ fid: String) async throws -> [RosterEntry] {
        APIClient.items(try await api.get("/families/\(fid)/members"), key: "members").compactMap { m in
            guard let id = m["id"] as? String else { return nil }
            return RosterEntry(id: id, familyId: fid, name: m["display_name"] as? String ?? "?", phone: m["phone"] as? String ?? "")
        }
    }
}

/// Family overview against the server (port of `HttpFamilyRepository`). Remind belongs to the Members work.
struct FamilyOverviewAPI {
    let api: APIClient

    func families() async throws -> [FamilyRef] {
        var out: [FamilyRef] = []
        for f in APIClient.items(try await api.get("/families"), key: "families") {
            guard let id = f["id"] as? String else { continue }
            let n = APIClient.items(try await api.get("/families/\(id)/members"), key: "members").count
            out.append(FamilyRef(id: id, name: f["name"] as? String ?? "", roleLabel: Self.roleLabel(f["role"] as? String ?? ""), memberCount: n))
        }
        return out
    }

    func overview(_ selected: String, now: Date) async throws -> FamilyOverview {
        let fid = try await SrvFamily.resolve(api, selected)
        let fam = try await api.get("/families/\(fid)")
        let ov = try await api.get("/families/\(fid)/overview")
        let phones = Dictionary(try await SrvFamily.members(api, fid).map { ($0.id, $0.phone) }, uniquingKeysWith: { a, _ in a })
        let members = APIClient.items(ov, key: "members").map { Self.member($0, now: now, phone: phones) }
        return FamilyOverview(id: fid, name: fam?["name"] as? String ?? "", members: members, updatedAt: now)
    }

    static func roleLabel(_ role: String) -> String {
        switch role { case "organizer": tr("owner"); case "caregiver": tr("caregiver"); default: tr("viewer") }
    }

    static func member(_ m: JSON, now: Date, phone: [String: String] = [:], calendar: Calendar = .current) -> DashMember {
        let id = m["member_id"] as? String ?? ""
        let overdue = (m["overdue"] as? [JSON]) ?? []
        let next = m["next"] as? JSON
        let last = SrvDate.parse(m["last_checkin_at"] as? String)
        let doneToday = last.map { calendar.isDate($0, inSameDayAs: now) } ?? false
        let focus = overdue.first ?? next
        let status: MemberStatus = !overdue.isEmpty ? .overdue
            : (next?["state"] as? String == "pending") ? .pending
            : doneToday ? .confirmed : .pending
        let kind = focus.map { CheckKind(serverType: $0["type"] as? String ?? "") }
        let title = focus?["title"] as? String ?? ""
        let question = kind == nil ? tr("no_check_in_routine") : (!title.isEmpty ? title : (kind!.question.isEmpty ? tr("confirm") : kind!.question))
        let due = overdue.first.flatMap { SrvDate.parse($0["due_at"] as? String) }
        let shown = focus.flatMap { SrvDate.parse($0["scheduled_at"] as? String) }
        // A confirmed person shows when they confirmed; the others show the time they were asked.
        let timeLabel = status == .confirmed ? last.map(FHTime.hm) : shown.map(FHTime.hm)
        return DashMember(id: id, name: m["display_name"] as? String ?? "?", question: question, timeLabel: timeLabel ?? "--:--",
                          status: status, phone: (m["phone"] as? String) ?? phone[id] ?? "",
                          overdueMinutes: due.map { max(0, Int(now.timeIntervalSince($0) / 60)) } ?? 0)
    }
}

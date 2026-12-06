import Foundation

/// One item of the server notification inbox (`GET /notifications`). `readAt` is the server's mark.
struct AppNotification: Identifiable, Equatable {
    let id: String
    let category: String   // routine_reminder | checkin_overdue | checkin_confirmed | emergency_request | emergency_acknowledged
    let familyId: String
    let occurrenceId: String?
    let createdAt: Date
    var readAt: Date?
    var read: Bool { readAt != nil }
}

/// Activity feed, read marks, acknowledgements and the notification inbox (port of `HttpActivityRepository`).
/// Events are created by the server; the app only reads them. Read marks are per signed-in account.
struct ActivityAPI {
    let api: APIClient

    func events(fid: String, limit: Int = 200) async throws -> [ActivityEvent] {
        APIClient.items(try await api.get("/families/\(fid)/events?limit=\(limit)"), key: "events").compactMap { event($0, fid) }
    }

    func markRead(fid: String, ids: [String]) async throws {
        guard !ids.isEmpty else { return }
        try await api.post("/families/\(fid)/events/read", body: ["ids": ids])
    }

    /// `eventId` is an SOS event id ("sos:<request id>"). The signed-in adult is the one who acknowledges.
    func acknowledge(eventId: String) async throws {
        try await api.post("/emergency/requests/\(eventId.replacingOccurrences(of: "sos:", with: ""))/acknowledge")
    }

    func notifications(before: String? = nil, limit: Int = 50) async throws -> (items: [AppNotification], next: String?) {
        var path = "/notifications?limit=\(limit)"
        if let before, let q = before.addingPercentEncoding(withAllowedCharacters: .alphanumerics) { path += "&before=\(q)" }
        let j = try await api.get(path)
        let items = APIClient.items(j, key: "notifications").compactMap { n -> AppNotification? in
            guard let id = n["id"] as? String, let at = SrvDate.parse(n["created_at"] as? String) else { return nil }
            return AppNotification(id: id, category: n["category"] as? String ?? "", familyId: n["family_id"] as? String ?? "",
                                   occurrenceId: n["occurrence_id"] as? String, createdAt: at, readAt: SrvDate.parse(n["read_at"] as? String))
        }
        let next = j?["next_before"] as? String
        return (items, (next?.isEmpty ?? true) ? nil : next)
    }

    /// Remind now (the server dedupes within 5 minutes). Returns the server's send time.
    func remind(fid: String, memberId: String) async throws -> Date {
        let r = try await api.post("/families/\(fid)/members/\(memberId)/remind")
        guard let at = SrvDate.parse(r?["sent_at"] as? String) else { throw APIError(status: 500, kind: .badResponse) }
        return at
    }

    func markNotificationRead(_ id: String) async throws { try await api.post("/notifications/\(id)/read") }
    func markAllNotificationsRead() async throws { try await api.post("/notifications/read-all") }

    func event(_ e: JSON, _ fid: String) -> ActivityEvent? {
        guard let id = e["id"] as? String, let at = SrvDate.parse(e["at"] as? String) else { return nil }
        let kind: EventKind
        switch e["kind"] as? String {
        case "overdue": kind = .overdue
        case "sosSent": kind = .sosSent
        case "sosAcknowledged": kind = .sosAcknowledged
        case "joined": kind = .joined
        default: kind = .confirmed
        }
        let acks = ((e["acks"] as? [JSON]) ?? []).compactMap { a -> Ack? in
            guard let who = a["account_id"] as? String, let t = SrvDate.parse(a["at"] as? String) else { return nil }
            return Ack(memberId: who, at: t)
        }
        return ActivityEvent(id: id, familyId: fid, memberId: e["member_id"] as? String ?? "", kind: kind, at: at,
                             read: e["read"] as? Bool ?? false, acks: acks, note: e["note"] as? String, refId: e["ref_id"] as? String)
    }
}

extension AppNotification {
    var title: String {
        switch category {
        case "routine_reminder": tr("check_in_reminders")
        case "checkin_overdue": tr("error_someone_has_not_confirmed")
        case "checkin_confirmed": tr("error_someone_has_confirmed")
        case "emergency_request": tr("someone_needs_help")
        case "emergency_acknowledged": tr("error_someone_received_sos")
        default: tr("notifications")
        }
    }
    var symbol: String {
        switch category {
        case "checkin_overdue": "exclamationmark.triangle"
        case "checkin_confirmed": "checkmark.circle"
        case "emergency_request": "sos"
        case "emergency_acknowledged": "checkmark.circle"
        default: "bell"
        }
    }
}

import Foundation

/// ISO-8601 from the server, with or without fractional seconds.
enum APIDate {
    static func parse(_ s: String?) -> Date? {
        guard let s else { return nil }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: s)
    }
}

/// Confirmations that could not reach the server yet. Retried with the SAME occurrence id (mirrors PrefsConfirmationOutbox).
final class ConfirmationOutbox: @unchecked Sendable {
    private let defaults: UserDefaults
    private let key = "confirm_outbox"
    private let lock = NSLock()
    init(defaults: UserDefaults = .standard) { self.defaults = defaults }
    func all() -> [String] { lock.withLock { defaults.stringArray(forKey: key) ?? [] } }
    func add(_ id: String) { lock.withLock { var l = defaults.stringArray(forKey: key) ?? []; if !l.contains(id) { l.append(id) }; defaults.set(l, forKey: key) } }
    func remove(_ id: String) { lock.withLock { defaults.set((defaults.stringArray(forKey: key) ?? []).filter { $0 != id }, forKey: key) } }
}

/// Check-in against the server. The occurrence id doubles as Idempotency-Key and client_event_id, so every retry
/// (outbox, widget + app race) is the same request. The returned time is the SERVER accepted time, never the device clock.
struct HTTPCheckInRepository: CheckInRepository {
    let api: APIClient
    let outbox: ConfirmationOutbox
    init(api: APIClient, outbox: ConfirmationOutbox = ConfirmationOutbox()) { self.api = api; self.outbox = outbox }

    var followsServer: Bool { true }

    func nextOccurrenceId() async throws -> String? {
        do {
            let r = try await api.get("/member/occurrences/next")
            return (r?["occurrence"] as? JSON)?["id"] as? String
        } catch let e as APIError { throw Self.map(e) } catch is NetworkError { throw RepositoryError.offline }
    }

    func fetch(_ id: String) async throws -> Occurrence {
        let j: JSON?
        do { j = try await api.get("/member/occurrences/\(id)") }
        catch let e as APIError { throw Self.map(e) }
        catch is NetworkError { throw RepositoryError.offline }
        guard let j, let oid = j["id"] as? String, let state = j["state"] as? String else { throw RepositoryError.notFound }
        let kind = Self.kind(j["type"] as? String)
        let title = j["title"] as? String
        let status: OccurrenceStatus = switch state {
        case "scheduled": .notDue
        case "pending", "overdue": .pending          // overdue can still be confirmed (late)
        case "confirmed", "late_confirmed": .confirmed
        case "expired": .expired
        default: .cancelled                          // cancelled, skipped
        }
        let scheduled = APIDate.parse(j["scheduled_at"] as? String)
        return Occurrence(
            id: oid,
            question: kind == .custom && !(title ?? "").isEmpty ? title! : kind.question,
            actionLabel: kind.action,
            recipients: (j["recipients"] as? [String]) ?? [],
            status: status,
            confirmedAt: APIDate.parse(j["confirmed_at"] as? String),
            dueLabel: status == .notDue ? scheduled.map(FHTime.hm) : nil,
            symbol: Self.symbol(kind))
    }

    func confirm(_ id: String) async throws -> Date {
        do { return try await post(id) }
        catch let e as APIError { throw Self.map(e) }
        catch is NetworkError { return try await reconcile(id) }
    }

    /// Timeout or offline: ask the server whether it already has it before calling it queued.
    private func reconcile(_ id: String) async throws -> Date {
        if let o = try? await fetch(id), o.status == .confirmed, let at = o.confirmedAt { return at }
        outbox.add(id)
        throw RepositoryError.offline
    }

    /// Runs when connectivity returns. Returns how many confirmations were delivered.
    func syncOutbox() async -> Int {
        var sent = 0
        for id in outbox.all() {
            do { _ = try await post(id); outbox.remove(id); sent += 1 }
            catch let e as APIError where Self.map(e) as? RepositoryError == .expired { outbox.remove(id) }
            catch {}
        }
        return sent
    }

    private func post(_ id: String) async throws -> Date {
        let r = try await api.post("/member/checkins", body: ["occurrence_id": id, "client_event_id": id, "source": "app"],
                                   headers: ["Idempotency-Key": id])
        guard let at = APIDate.parse(r?["accepted_at"] as? String) else { throw APIError(status: 200, kind: .badResponse) }
        return at
    }

    /// Server error code -> repository error (OCCURRENCE_EXPIRED / OCCURRENCE_CLOSED / PAIRING_INVALID = expired).
    static func map(_ e: APIError) -> Error {
        switch e.kind {
        case .occurrenceExpired, .occurrenceClosed, .pairingInvalid: RepositoryError.expired
        case .occurrenceNotDue: RepositoryError.notDue
        case .notFound: RepositoryError.notFound
        default: e
        }
    }

    /// Server routine type -> kind (unknown types fall back to custom).
    static func kind(_ type: String?) -> CheckKind {
        switch type {
        case "daily_checkin", "good_morning": .health
        case "medication": .medicine
        case "arrived_school": .school
        case "arrived_home": .home
        case "meal": .meal
        case "arrived_work": .work
        case "good_night": .sleep
        case "arrived_safely": .arrival
        default: .custom
        }
    }
    static func symbol(_ k: CheckKind) -> String {
        switch k {
        case .health: "heart"
        case .medicine: "pills"
        case .school: "graduationcap"
        case .home: "house"
        case .meal: "fork.knife"
        case .work: "briefcase"
        case .sleep: "moon"
        case .arrival: "mappin"
        case .custom: "sparkles"
        }
    }
}

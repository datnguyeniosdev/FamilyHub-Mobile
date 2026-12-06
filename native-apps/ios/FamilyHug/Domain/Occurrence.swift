import Foundation

enum OccurrenceStatus: Equatable { case pending, confirmed, expired, cancelled, notDue }

/// One scheduled ask. Confirming twice is harmless (BR-03).
struct Occurrence: Identifiable, Equatable {
    let id: String
    let question: String
    let actionLabel: String
    let recipients: [String]
    var status: OccurrenceStatus
    /// Server receive time. Never taken from the device clock (BR-04).
    var confirmedAt: Date? = nil
    var dueLabel: String? = nil
    var symbol: String = "heart"
}

enum ConfirmOutcome: Equatable {
    case confirmed(Date)
    case alreadyConfirmed(Date)
    /// Not delivered yet. Must NOT be shown as success.
    case queued
    case expired
}

enum RepositoryError: Error, Equatable { case offline, notFound, expired, notDue }

protocol CheckInRepository: Sendable {
    func fetch(_ id: String) async throws -> Occurrence
    func confirm(_ id: String) async throws -> Date
    /// Id of the occurrence Home should show (server: GET /member/occurrences/next). nil = nothing due.
    func nextOccurrenceId() async throws -> String?
    /// Delivers queued confirmations (HTTP only). Returns how many reached the server.
    func syncOutbox() async -> Int
    var followsServer: Bool { get }
}

extension CheckInRepository {
    /// true for the HTTP repository: Home asks the server which occurrence is next.
    var followsServer: Bool { false }
    func nextOccurrenceId() async throws -> String? { nil }
    func syncOutbox() async -> Int { 0 }
}

/// No data source (the watch until the phone link exists, or a build without a server): every call fails honestly.
/// Never a canned occurrence and never a fake confirmation.
struct UnavailableCheckInRepository: CheckInRepository {
    func fetch(_ id: String) async throws -> Occurrence { throw RepositoryError.offline }
    func confirm(_ id: String) async throws -> Date { throw RepositoryError.offline }
}

#if DEBUG
/// Demo adapter (DEBUG `-fhDemo`, tests, watch preview). `HTTPCheckInRepository` (Core/API/CheckInAPI.swift) is used when `env.live`.
actor InMemoryCheckInRepository: CheckInRepository {
    var offline = false
    private let latency: Duration
    private var store: [String: Occurrence] = [
        "oc-demo": Occurrence(id: "oc-demo", question: "Hôm nay bà có khỏe không?", actionLabel: "im_ok", recipients: ["Mẹ Hà", "Bố Minh"], status: .pending),   // i18n:demo
        "oc-early": Occurrence(id: "oc-early", question: "Con đã đến trường chưa?", actionLabel: "im_at_school", recipients: ["Mẹ Hà"], status: .notDue, dueLabel: "13:00", symbol: "graduationcap"),   // i18n:demo
        "oc-old": Occurrence(id: "oc-old", question: "Bạn đã uống thuốc chưa?", actionLabel: "i_took_my_medicine", recipients: ["Mẹ Hà"], status: .expired, symbol: "pills"),   // i18n:demo
    ]

    init(latency: Duration = .milliseconds(700)) { self.latency = latency }

    func setOffline(_ value: Bool) { offline = value }
    func nextOccurrenceId() async throws -> String? { "oc-demo" }

    func fetch(_ id: String) async throws -> Occurrence {
        try await Task.sleep(for: latency)
        guard let o = store[id] else { throw RepositoryError.notFound }
        return o
    }

    func confirm(_ id: String) async throws -> Date {
        try await Task.sleep(for: latency)
        if offline { throw RepositoryError.offline }
        guard var o = store[id] else { throw RepositoryError.notFound }
        if o.status == .expired { throw RepositoryError.expired }
        if let at = o.confirmedAt { return at }
        let now = Date()
        o.status = .confirmed
        o.confirmedAt = now
        store[id] = o
        return now
    }
}
#endif

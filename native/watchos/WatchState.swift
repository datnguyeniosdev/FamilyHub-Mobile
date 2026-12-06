import Foundation

// Watch protocol v1 model (docs/watch-protocol.md). Shared with the widget target.

enum CheckState: String, Codable {
    case pending, sending, confirmed, queued, failed, alreadyConfirmed, notDue, expired
}

struct CheckIn: Codable, Equatable {
    var occurrenceId: String
    var question: String?
    var actionLabel: String?
    var state: CheckState
    var confirmedAt: String?
    var dueLabel: String?
}

struct WorstPerson: Codable, Equatable {
    var name: String?
    var overdueMinutes: Int?
}

struct FamilySummary: Codable, Equatable {
    var name: String?
    var confirmed: Int?
    var pending: Int?
    var overdue: Int?
    var total: Int?
    var worst: WorstPerson?

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Keys.self)
        name = try? c.decode(String.self, forKey: .name)
        confirmed = try? c.decode(Int.self, forKey: .confirmed)
        pending = try? c.decode(Int.self, forKey: .pending)
        overdue = try? c.decode(Int.self, forKey: .overdue)
        total = try? c.decode(Int.self, forKey: .total)
        worst = try? c.decode(WorstPerson.self, forKey: .worst) // missing or malformed => nil
    }
    private enum Keys: String, CodingKey { case name, confirmed, pending, overdue, total, worst }

    /// Missing `total` is computed from the three counts.
    var totalCount: Int { total ?? ((confirmed ?? 0) + (pending ?? 0) + (overdue ?? 0)) }
}

struct CallTarget: Codable, Equatable {
    var name: String?
    var phone: String
}

struct NextItem: Codable, Equatable {
    var time: String?
    var question: String?
}

struct WatchState: Codable, Equatable {
    var v = 1
    var updatedAt: String?
    var signedIn = false
    var lang = "vi"
    var locked = true
    var seesFamily = false
    var checkIn: CheckIn?
    var family: FamilySummary?
    var call: CallTarget?
    var next: NextItem?

    static let staleAfter: TimeInterval = 15 * 60

    init() {}

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Keys.self)
        v = try c.decode(Int.self, forKey: .v)
        guard v == 1 else { throw DecodingError.dataCorruptedError(forKey: .v, in: c, debugDescription: "v") }
        signedIn = (try? c.decode(Bool.self, forKey: .signedIn)) ?? false
        guard signedIn else { return } // signed out: no other personal data is kept
        updatedAt = try? c.decode(String.self, forKey: .updatedAt)
        lang = (try? c.decode(String.self, forKey: .lang)) ?? "vi"
        locked = (try? c.decode(Bool.self, forKey: .locked)) ?? true // unknown => private
        seesFamily = (try? c.decode(Bool.self, forKey: .seesFamily)) ?? false
        checkIn = try? c.decode(CheckIn.self, forKey: .checkIn) // unknown state => no request
        call = try? c.decode(CallTarget.self, forKey: .call)
        next = try? c.decode(NextItem.self, forKey: .next)
        if seesFamily { family = try? c.decode(FamilySummary.self, forKey: .family) }
    }

    private enum Keys: String, CodingKey {
        case v, updatedAt, signedIn, lang, locked, seesFamily, checkIn, family, call, next
    }

    static func decode(_ json: String) -> WatchState? {
        try? JSONDecoder().decode(WatchState.self, from: Data(json.utf8))
    }

    var isVietnamese: Bool { lang != "en" }
    var updated: Date? { updatedAt.flatMap(Iso.parse) }
    func isStale(_ now: Date = Date()) -> Bool {
        guard let u = updated else { return true }
        return now.timeIntervalSince(u) > Self.staleAfter
    }
}

enum Iso {
    static func parse(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: s)
    }
    static func hhmm(_ s: String?) -> String? {
        guard let s, let d = parse(s) else { return nil }
        return d.formatted(date: .omitted, time: .shortened)
    }
}

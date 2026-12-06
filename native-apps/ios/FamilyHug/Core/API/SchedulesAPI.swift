import Foundation

/// Server routine type (stable id) <-> the app's CheckKind (mirrors Flutter `server_kinds.dart`). Unknown types are custom.
extension CheckKind {
    init(serverType t: String) {
        switch t {
        case "daily_checkin", "good_morning": self = .health
        case "medication": self = .medicine
        case "arrived_school": self = .school
        case "arrived_home": self = .home
        case "meal": self = .meal
        case "arrived_work": self = .work
        case "good_night": self = .sleep
        case "arrived_safely": self = .arrival
        default: self = .custom
        }
    }
    var serverType: String {
        switch self {
        case .health: "daily_checkin"
        case .medicine: "medication"
        case .school: "arrived_school"
        case .home: "arrived_home"
        case .meal: "meal"
        case .work: "arrived_work"
        case .sleep: "good_night"
        case .arrival: "arrived_safely"
        case .custom: "custom"
        }
    }
}

struct RoutineTemplate: Equatable { let type: String; let defaultTime: String; let defaultGraceMinutes: Int }

struct RoutineOccurrence: Identifiable, Equatable {
    let id: String
    let routineId: String
    let memberId: String
    let state: String            // scheduled | pending | confirmed | overdue | late_confirmed | skipped | cancelled | expired
    let scheduledAt: Date?
    let confirmedAt: Date?
}

/// Routines against the server (port of `HttpSchedulesRepository`). Differences from the app model, on purpose and visible:
/// - A routine has ONE member: saving a new schedule for several people creates one routine per person.
/// - The server has one overdue alert, always to organizers/caregivers: `repeatEveryMin` and `notifyAdmins` are not stored.
///   `overdueAfterMin` is the routine's grace period.
/// - A routine's type cannot be changed after it is created (PATCH ignores it); edits change time, days, grace and title.
/// - Times are SAVED IN UTC (`timezone: "UTC"`, repeat days shifted across midnight) and SHOWN in the device's current zone
///   (`ScheduleTimeZone`); a routine saved in another zone (legacy) is converted from the zone the server reports.
/// - A pause that starts in the future and "skip next" have no server support: callers must say so, not fake it.
struct SchedulesAPI {
    let api: APIClient
    var calendar = Calendar.current
    /// The zone times are shown in (the device's current one; tests inject another).
    var zone = TimeZone.current

    func list(_ selected: String) async throws -> (familyId: String, items: [Schedule]) {
        let fid = try await SrvFamily.resolve(api, selected)
        let j = try await api.get("/families/\(fid)/routines")
        return (fid, APIClient.items(j, key: "routines").compactMap(schedule))
    }

    func get(_ id: String) async throws -> Schedule {
        guard let s = schedule(try await api.get("/routines/\(id)") ?? [:]) else { throw APIError(status: 500, kind: .badResponse) }
        return s
    }

    /// Creates one routine per member (new) or patches one (existing). Returns what the server now holds.
    func save(_ d: ScheduleDraft, selected: String) async throws -> [Schedule] {
        if d.editingId.isEmpty {
            let fid = try await SrvFamily.resolve(api, selected)
            var out: [Schedule] = []
            for m in d.memberIds {
                var body = Self.body(d, zone: zone)
                body["member_id"] = m; body["type"] = d.kind.serverType
                guard let r = try await api.post("/families/\(fid)/routines", body: body), let s = schedule(r) else { throw APIError(status: 500, kind: .badResponse) }
                out.append(s)
            }
            return out
        }
        guard let r = try await api.patch("/routines/\(d.editingId)", body: Self.body(d, zone: zone)), let s = schedule(r) else { throw APIError(status: 500, kind: .badResponse) }
        return [s]
    }

    func delete(_ id: String) async throws { try await api.delete("/routines/\(id)") }

    /// Back to running: enabled again and not paused. Both calls are idempotent on the server.
    func resume(_ id: String) async throws -> Schedule {
        try await api.patch("/routines/\(id)", body: ["enabled": true])
        try await api.post("/routines/\(id)/resume")
        return try await get(id)
    }

    /// Stop until switched on again.
    func stop(_ id: String) async throws -> Schedule {
        try await api.patch("/routines/\(id)", body: ["enabled": false])
        return try await get(id)
    }

    /// Paused through the end of `lastDay` (inclusive).
    func pause(_ id: String, through lastDay: Date) async throws -> Schedule {
        let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: lastDay))!
        try await api.post("/routines/\(id)/pause", body: ["until": SrvDate.string(end)])
        return try await get(id)
    }

    func templates() async throws -> [RoutineTemplate] {
        APIClient.items(try await api.get("/routine-templates"), key: "templates").map {
            RoutineTemplate(type: $0["type"] as? String ?? "", defaultTime: $0["default_time"] as? String ?? "09:00",
                            defaultGraceMinutes: $0["default_grace_minutes"] as? Int ?? 30)
        }
    }

    func occurrences(_ routineId: String, limit: Int = 30) async throws -> [RoutineOccurrence] {
        APIClient.items(try await api.get("/routines/\(routineId)/occurrences?limit=\(limit)"), key: "occurrences").map {
            RoutineOccurrence(id: $0["id"] as? String ?? "", routineId: routineId, memberId: $0["member_id"] as? String ?? "",
                              state: $0["state"] as? String ?? "", scheduledAt: SrvDate.parse($0["scheduled_at"] as? String),
                              confirmedAt: SrvDate.parse($0["confirmed_at"] as? String))
        }
    }

    /// The editor shows device-zone time; the server gets UTC (`local_time` in UTC, `timezone: "UTC"`, days shifted).
    static func body(_ d: ScheduleDraft, zone: TimeZone = .current) -> JSON {
        let utc = ScheduleTimeZone.toUTC(.init(minutes: d.minutes, weekdays: d.weekdays), from: zone)
        var b: JSON = ["local_time": ScheduleRules.hm(utc.minutes), "timezone": "UTC", "repeat_days": utc.weekdays.sorted(),
                       "grace_minutes": d.rules.overdueAfterMin]
        if d.kind == .custom { b["title"] = d.customQuestion.trimmingCharacters(in: .whitespacesAndNewlines) }
        return b
    }

    func schedule(_ r: JSON) -> Schedule? {
        guard let id = r["id"] as? String, let t = (r["local_time"] as? String)?.split(separator: ":"), t.count == 2,
              let h = Int(t[0]), let m = Int(t[1]) else { return nil }
        // Saved zone -> the device's zone (UTC when the server does not say).
        let shown = ScheduleTimeZone.display(.init(minutes: h * 60 + m, weekdays: Set((r["repeat_days"] as? [Int]) ?? [])),
                                             savedIn: r["timezone"] as? String, to: zone)
        let paused = r["paused"] as? Bool == true
        let until = SrvDate.parse(r["paused_until"] as? String)
        var s = Schedule(id: id, familyId: r["family_id"] as? String ?? "", memberIds: [r["member_id"] as? String ?? ""],
                         kind: CheckKind(serverType: r["type"] as? String ?? ""), minutes: shown.minutes,
                         weekdays: shown.weekdays, customQuestion: r["title"] as? String ?? "")
        s.rules = ReminderRules(repeatEveryMin: 0, overdueAfterMin: r["grace_minutes"] as? Int ?? 30, notifyAdmins: true)
        // An open-ended pause has no date in the app model: show it as stopped.
        s.active = (r["enabled"] as? Bool ?? true) && !(paused && until == nil)
        if paused, let until {
            // The server holds the exclusive end; the app shows the last paused day.
            s.pausedUntil = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: until))
        }
        return s
    }
}

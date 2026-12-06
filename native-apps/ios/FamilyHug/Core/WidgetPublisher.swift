import Foundation
import WidgetKit

/// Writes what the five widgets show into the App Group (same keys and group as the Flutter publisher, so the widget
/// sources in native/ios/WidgetExtension work unchanged). Honest by construction:
///  - "confirmed" is written only after the server accepted it (the caller passes the real state);
///  - `updatedAt` is always written, so a widget can show it is stale;
///  - a tap on the widget only leaves `pendingConfirmId`; the app sends it the next time it is active.
@MainActor
enum WidgetPublisher {
    static let groupId = "group.vn.familyhug.family_hug"
    private static var store: UserDefaults? { UserDefaults(suiteName: groupId) }

    /// W01 Quick check-in.
    static func publishCheckIn(_ o: Occurrence?, state: HeroState, hideSensitive: Bool = true) {
        guard let s = store else { return }
        let iso = ISO8601DateFormatter()
        func set(_ k: String, _ v: String?) { s.set(v ?? "", forKey: k) }   // "" = not set (widgets read it that way)
        set("occurrenceId", o?.id)
        set("question", o?.question)
        set("actionLabel", o?.actionLabel)
        set("dueLabel", o?.dueLabel)
        set("checkInState", stateString(state))
        switch state {
        case .confirmed(let at), .alreadyConfirmed(let at): set("confirmedAt", iso.string(from: at))
        default: break
        }
        if o == nil { set("checkInState", nil) }
        if let data = try? JSONEncoder().encode(o?.recipients ?? []) { s.set(data, forKey: "recipients") }
        s.set(hideSensitive, forKey: "hideSensitive")
        s.set(iso.string(from: Date()), forKey: "updatedAt")
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// The state string a widget reads (`checkInState`). A widget cannot see the network, so "sending" is written as "queued"
    /// (waiting for the app), never as confirmed. Pure, unit tested.
    static func stateString(_ state: HeroState) -> String {
        switch state {
        case .pending: "pending"
        case .submitting: "queued"
        case .confirmed: "confirmed"
        case .alreadyConfirmed: "alreadyConfirmed"
        case .queued: "queued"
        case .failed: "failed"
        case .notDue: "notDue"
        case .expired: "expired"
        }
    }

    /// W02 overview, W03 next schedule, W05 call. `overdueList` (most overdue first) and `schedules` (next three) feed the
    /// larger styles. Written with its own time (`familyUpdatedAt`) so check-in and family data go stale independently.
    static func publishFamily(at updatedAt: Date = Date(), name: String, confirmed: Int, pending: Int, overdue: Int, nextTime: String?, nextQuestion: String?,
                              callName: String?, callPhone: String?, overdueList: [OverdueItem] = [], schedules: [ScheduleItem] = []) {
        guard let s = store else { return }
        s.set(name, forKey: "familyName")
        s.set(confirmed, forKey: "confirmedCount"); s.set(pending, forKey: "pendingCount"); s.set(overdue, forKey: "overdueCount")
        s.set(nextTime ?? "", forKey: "nextTime"); s.set(nextQuestion ?? "", forKey: "nextQuestion")
        s.set(callName ?? "", forKey: "callName"); s.set(callPhone ?? "", forKey: "callPhone")
        if let d = try? JSONEncoder().encode(overdueList) { s.set(d, forKey: "overdueList") }
        if let d = try? JSONEncoder().encode(schedules) { s.set(d, forKey: "nextSchedules") }
        s.set(ISO8601DateFormatter().string(from: updatedAt), forKey: "familyUpdatedAt")   // when the SERVER data was read
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// The family numbers are unavailable (not loaded, signed out): remove them so widgets show "no data", not zeros.
    static func clearFamily() {
        guard let s = store else { return }
        for k in ["familyName", "nextTime", "nextQuestion", "familyUpdatedAt"] { s.set("", forKey: k) }
        for k in ["overdueList", "nextSchedules", "confirmedCount", "pendingCount", "overdueCount"] { s.removeObject(forKey: k) }
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// W05 only (a member Home knows nobody's counts: it must not write zeros as if they were fresh numbers).
    static func publishCall(name: String, phone: String) {
        guard let s = store else { return }
        s.set(name, forKey: "callName"); s.set(phone, forKey: "callPhone")
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// W01 large: the last few things that happened (already translated, from the app's own activity list).
    static func publishRecent(_ lines: [ActivityLine]) {
        guard let s = store, let d = try? JSONEncoder().encode(Array(lines.prefix(3))) else { return }
        s.set(d, forKey: "recentActivity")
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// The language the user chose (`system`, `vi`, `en`, ...). The extension resolves its own strings from it.
    static func publishLanguage(_ raw: String) {
        guard let s = store, s.string(forKey: "fh.lang") != raw else { return }
        s.set(raw, forKey: "fh.lang")
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// The occurrence id a widget tap left behind, if any. Reading it clears it (a request is sent once).
    static func takePendingConfirm() -> String? {
        guard let s = store, let id = s.string(forKey: "pendingConfirmId"), !id.isEmpty else { return nil }
        s.set("", forKey: "pendingConfirmId")
        return id
    }

    /// Sign-out: nothing of the family stays readable from the Home Screen.
    static func clear() {
        guard let s = store else { return }
        for k in ["occurrenceId", "question", "actionLabel", "dueLabel", "checkInState", "confirmedAt", "familyName", "nextTime",
                  "nextQuestion", "callName", "callPhone", "pendingConfirmId", "familyUpdatedAt"] { s.set("", forKey: k) }
        for k in ["recipients", "recentActivity", "overdueList", "nextSchedules"] { s.removeObject(forKey: k) }
        for k in ["confirmedCount", "pendingCount", "overdueCount"] { s.removeObject(forKey: k) }
        s.set("", forKey: "updatedAt")
        WidgetCenter.shared.reloadAllTimelines()
        Task { await LiveActivityManager.shared.endAll() }   // a lock-screen card must not outlive the session
    }
}

/// Where a widget or notification link goes (`familyhug:///checkin/<id>`, `familyhug:///schedules`, `familyhug:///`).
enum DeepLink {
    static func route(for url: URL) -> (tab: Tab, route: Route?)? {
        guard url.scheme == "familyhug" else { return nil }
        let parts = url.path.split(separator: "/").map(String.init)
        switch parts.first {
        case "checkin" where parts.count > 1: return (.home, .checkIn(parts[1]))
        case "schedules": return (.schedules, nil)
        case "history": return (.history, nil)
        case "overdue": return (.home, .overdue)     // W02 when someone is overdue
        case "help": return (.home, nil)             // W04 and the Help Live Activity: opens Home, where the button is; never sends
        case "family": return (.family, nil)
        case "inbox": return (.home, .inbox)
        default: return (.home, nil)
        }
    }
}

/// W03: the next three routines from now (today's remaining ones first, then tomorrow's earliest). Pure, unit tested.
/// Paused routines are skipped. Question text is translated here, in the app language, and written as display text.
enum NextSchedules {
    static func upcoming(_ items: [Schedule], now: Date, calendar: Calendar = .current, limit: Int = 3) -> [ScheduleItem] {
        let c = calendar.dateComponents([.hour, .minute], from: now)
        let nowMin = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        return items.filter { !$0.isPaused(now, calendar: calendar) }
            .sorted { ($0.minutes < nowMin ? $0.minutes + 1440 : $0.minutes) < ($1.minutes < nowMin ? $1.minutes + 1440 : $1.minutes) }
            .prefix(limit).map { ScheduleItem(time: $0.timeLabel, question: L($0.question)) }
    }
}

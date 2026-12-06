// Compiled into the app AND the widget extension: data read from the App Group, the honest-state rules and the
// widget-side string lookup. No hard-coded Vietnamese: every text is a KEY from docs/i18n/strings-widgets.json.
import Foundation
import SwiftUI
import WidgetKit

enum WidgetGroup {
    static let id = "group.vn.familyhug.family_hug"
    static var store: UserDefaults? { UserDefaults(suiteName: id) }
}

struct OverdueItem: Codable, Equatable { var name: String; var minutes: Int }
struct ScheduleItem: Codable, Equatable { var time: String; var question: String }
struct ActivityLine: Codable, Equatable { var text: String; var time: String }

// MARK: Strings (the extension has its own bundle; the app carries the same catalog as table "Widgets" for the gallery)

enum W {
    static let supported = ["vi", "en", "ja", "ko"]

    /// Language the app chose, copied into the App Group as `fh.lang` ("system", "vi", "en", ...).
    static var code: String { resolve(raw: WidgetGroup.store?.string(forKey: "fh.lang"), preferred: Locale.preferredLanguages) }
    static var locale: Locale { Locale(identifier: code) }

    /// "system" (or nothing saved) follows the device's first language when supported, Vietnamese otherwise.
    static func resolve(raw: String?, preferred: [String]) -> String {
        if let raw, supported.contains(raw) { return raw }
        let first = preferred.first ?? "vi"
        return supported.first { first.hasPrefix($0) } ?? "vi"
    }

    private static func lookup(_ key: String, _ code: String) -> String? {
        let none = "\u{0}missing"
        guard let b = Bundle.main.path(forResource: code, ofType: "lproj").flatMap({ Bundle(path: $0) }) else { return nil }
        for table in [nil, "Widgets"] {
            let v = b.localizedString(forKey: key, value: none, table: table)
            if v != none { return v }
        }
        return nil
    }

    /// The chosen language, else English, else the key itself (so a missing string is visible, never blank).
    static func t(_ key: String) -> String {
        let c = code
        return lookup(key, c) ?? (c == "en" ? nil : lookup(key, "en")) ?? key
    }
    static func t(_ key: String, _ args: CVarArg...) -> String { String(format: t(key), locale: locale, arguments: args) }

    /// Clock time in the chosen language ("08:05", "8:05 AM").
    static func time(_ d: Date) -> String { d.formatted(.dateTime.hour().minute().locale(locale)) }

    static func minutes(_ m: Int) -> String {
        if m < 60 { return t("widget_value_min", m) }
        let h = m / 60, r = m % 60
        return r == 0 ? t("widget_value_h", h) : t("widget_value_h_value", h, String(format: "%02d", r))
    }
}

// MARK: Rules (pure, unit tested)

enum WidgetRules {
    static let staleAfter: TimeInterval = 15 * 60

    /// Older than 15 minutes, or never written: stale. Stale data must never look live.
    static func isStale(updatedAt: Date?, now: Date) -> Bool {
        guard let updatedAt else { return true }
        return now.timeIntervalSince(updatedAt) > staleAfter
    }

    /// Names and questions are hidden when the app asked for it or the system redacts for privacy (locked device).
    static func hidesDetail(hideSensitive: Bool, privacy: Bool) -> Bool { hideSensitive || privacy }

    enum CheckIn: Equatable { case none, stale, pending, queued, confirmed, failed, notDue, expired, other }

    /// What the check-in widget shows for the state string the app wrote. A widget cannot see the network, so there is no "sending".
    static func checkIn(state: String, hasOccurrence: Bool, stale: Bool) -> CheckIn {
        if state.isEmpty || !hasOccurrence { return .none }
        if stale { return .stale }
        switch state {
        case "pending": return .pending
        case "queued": return .queued
        case "confirmed", "alreadyConfirmed": return .confirmed
        case "failed": return .failed
        case "notDue": return .notDue
        case "expired": return .expired
        default: return .other
        }
    }
}

/// How late: light under 30 minutes, medium 30-60, heavy over 60 (same thresholds as the app's `OverdueLevel`).
enum WidgetLevel: Equatable {
    case light, medium, heavy
    init(minutes: Int) { self = minutes > 60 ? .heavy : (minutes >= 30 ? .medium : .light) }
    var key: String { switch self { case .light: "widget_level_light"; case .medium: "widget_level_medium"; case .heavy: "widget_level_heavy" } }
    var symbol: String { switch self { case .light: "clock.fill"; case .medium: "exclamationmark.triangle.fill"; case .heavy: "exclamationmark.octagon.fill" } }
    /// Heavy red, medium amber, light grey. The word and the icon shape say it too, never colour alone.
    var color: Color { switch self { case .light: Brand.dotOff; case .medium: Color(hex: 0xE0A100); case .heavy: Brand.emergency } }
}

/// Where a widget tap goes. One place so the app's `DeepLink` and the tests agree.
enum WidgetLink {
    static let home = URL(string: "familyhug:///")!
    static let schedules = URL(string: "familyhug:///schedules")!
    static let overdue = URL(string: "familyhug:///overdue")!
    static let help = URL(string: "familyhug:///help")!      // opens Home; it never sends
    static func checkIn(_ id: String?) -> URL { id.flatMap { $0.isEmpty ? nil : URL(string: "familyhug:///checkin/\($0)") } ?? home }
    /// A phone number for the dialer: digits and "+" only; nil when nothing is left.
    static func tel(_ phone: String) -> URL? {
        let p = phone.filter { $0.isNumber || $0 == "+" }
        return p.isEmpty ? nil : URL(string: "tel:\(p)")
    }
}

// MARK: Entry

struct WidgetEntry: TimelineEntry {
    var date: Date
    // W01
    var question = ""
    var actionLabel = ""
    var occurrenceId: String?
    var state = ""
    var confirmedAt: Date?
    var dueLabel = ""
    var recipients: [String] = []
    var activity: [ActivityLine] = []
    var updatedAt: Date?
    // W02, W03, W05
    var familyName = ""
    var confirmed = 0, pending = 0, overdue = 0
    var overdueList: [OverdueItem] = []
    var schedules: [ScheduleItem] = []
    var callName = ""
    var callPhone = ""
    var familyUpdatedAt: Date?
    var hideSensitive = true
    /// Only the DEBUG gallery sets this; it is drawn as "sample" there.
    var isSample = false

    var total: Int { confirmed + pending + overdue }
    func checkInStale(now: Date? = nil) -> Bool { WidgetRules.isStale(updatedAt: updatedAt, now: now ?? date) }
    func familyStale(now: Date? = nil) -> Bool { WidgetRules.isStale(updatedAt: familyUpdatedAt, now: now ?? date) }
    func checkIn(now: Date? = nil) -> WidgetRules.CheckIn {
        WidgetRules.checkIn(state: state, hasOccurrence: occurrenceId != nil, stale: checkInStale(now: now))
    }

    static func load(at at: Date = .now, store s: UserDefaults? = WidgetGroup.store) -> WidgetEntry {
        let iso = ISO8601DateFormatter()
        func date(_ k: String) -> Date? { s?.string(forKey: k).flatMap { iso.date(from: $0) } }
        func list<T: Decodable>(_ k: String) -> [T] { (s?.data(forKey: k)).flatMap { try? JSONDecoder().decode([T].self, from: $0) } ?? [] }
        var e = WidgetEntry(date: at)
        e.question = s?.string(forKey: "question") ?? ""
        e.actionLabel = s?.string(forKey: "actionLabel") ?? ""
        e.occurrenceId = s?.string(forKey: "occurrenceId").flatMap { $0.isEmpty ? nil : $0 }   // "" = not set
        e.state = s?.string(forKey: "checkInState") ?? ""
        e.confirmedAt = date("confirmedAt")
        e.dueLabel = s?.string(forKey: "dueLabel") ?? ""
        e.recipients = list("recipients")
        e.activity = list("recentActivity")
        e.updatedAt = date("updatedAt")
        e.familyName = s?.string(forKey: "familyName") ?? ""
        e.confirmed = s?.integer(forKey: "confirmedCount") ?? 0
        e.pending = s?.integer(forKey: "pendingCount") ?? 0
        e.overdue = s?.integer(forKey: "overdueCount") ?? 0
        e.overdueList = list("overdueList")
        e.schedules = list("nextSchedules")
        e.callName = s?.string(forKey: "callName") ?? ""
        e.callPhone = s?.string(forKey: "callPhone") ?? ""
        e.familyUpdatedAt = date("familyUpdatedAt")
        e.hideSensitive = s?.object(forKey: "hideSensitive") as? Bool ?? true   // default: protect
        return e
    }
}

#if DEBUG
extension WidgetEntry {
    /// SAMPLE values for the debug gallery and placeholders. Never read from the App Group, never shipped as data.
    static func sample(state: String = "pending", now: Date = .now, stale: Bool = false, hide: Bool = false) -> WidgetEntry {
        var e = WidgetEntry(date: now)
        e.question = "Hôm nay bà có khỏe không?"   // i18n:demo
        e.actionLabel = "Tôi vẫn khỏe"             // i18n:demo
        e.occurrenceId = "oc-demo"
        e.state = state
        e.confirmedAt = now.addingTimeInterval(-120)
        e.dueLabel = "13:00"
        e.recipients = ["Mẹ Hà", "Bố Minh"]        // i18n:demo
        e.activity = [ActivityLine(text: "Bà Ba đã xác nhận", time: "08:05"), ActivityLine(text: "Đã nhắc Cu Tí", time: "07:40"), ActivityLine(text: "Ông Năm đã xác nhận", time: "08:10")]   // i18n:demo
        e.updatedAt = now.addingTimeInterval(stale ? -3600 : -120)
        e.familyName = "Gia đình Nguyễn"           // i18n:demo
        e.confirmed = 3; e.pending = 1; e.overdue = 2
        e.overdueList = [OverdueItem(name: "Bé Na", minutes: 130), OverdueItem(name: "Nam", minutes: 45), OverdueItem(name: "Cu Tí", minutes: 20)]   // i18n:demo
        e.schedules = [ScheduleItem(time: "12:00", question: "Bạn đã uống thuốc chưa?"), ScheduleItem(time: "17:30", question: "Bạn đã về nhà chưa?"), ScheduleItem(time: "20:00", question: "Hôm nay có khỏe không?")]   // i18n:demo
        e.callName = "Hà"; e.callPhone = "0900000000"   // i18n:demo
        e.familyUpdatedAt = e.updatedAt
        e.hideSensitive = hide
        e.isSample = true
        return e
    }
}
#endif

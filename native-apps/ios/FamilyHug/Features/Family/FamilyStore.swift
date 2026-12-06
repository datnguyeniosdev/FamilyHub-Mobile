import Foundation
import Observation
import SwiftUI

enum MemberStatus { case confirmed, pending, overdue }

/// How late, in three levels: light under 30 minutes, medium 30-60, heavy over 60. Always shown as text and icon.
enum OverdueLevel {
    case light, medium, heavy
    init(minutes: Int) { self = minutes > 60 ? .heavy : (minutes >= 30 ? .medium : .light) }
    var text: String { switch self { case .light: tr("light"); case .medium: tr("medium"); case .heavy: tr("heavy") } }
    var symbol: String { switch self { case .light: "clock.fill"; case .medium: "exclamationmark.triangle.fill"; case .heavy: "exclamationmark.octagon.fill" } }
    /// Icon colour follows how serious it is (red, amber, grey); the word next to it says it too, never colour alone.
    var iconColor: Color { switch self { case .light: Brand.dotOff; case .medium: Color(hex: 0xE0A100); case .heavy: Brand.emergency } }
}

/// How long, in the app language (also what VoiceOver speaks): 45 min, 1 h, 2 h 10.
func overdueLabel(_ minutes: Int) -> String {
    if minutes < 60 { return tr("value_min", minutes) }
    let h = minutes / 60, m = minutes % 60
    return m == 0 ? tr("value_h", h) : tr("value_h_value", h, String(format: "%02d", m))
}

/// Reminder is a one-tap action that updates in place: idle -> sending -> sent / failed.
enum RemindState: Equatable { case idle, sending, sent, failed }

struct Reminder: Equatable {
    var state: RemindState = .idle
    var at: Date? = nil
}

struct DashMember: Identifiable, Equatable {
    let id: String
    let name: String
    let question: String
    let timeLabel: String
    let status: MemberStatus
    let phone: String
    var overdueMinutes = 0
    var level: OverdueLevel { OverdueLevel(minutes: overdueMinutes) }
}

struct FamilyOverview {
    let id: String
    let name: String
    let members: [DashMember]
    let updatedAt: Date

    var total: Int { members.count }
    var confirmed: Int { members.filter { $0.status == .confirmed }.count }
    var pending: Int { members.filter { $0.status == .pending }.count }
    var overdue: Int { members.filter { $0.status == .overdue }.count }
    /// Overdue people, the most overdue first. The dashboard and the list use this order.
    var overdueSorted: [DashMember] { members.filter { $0.status == .overdue }.sorted { $0.overdueMinutes > $1.overdueMinutes } }
    /// Who confirmed, latest first (activity strip).
    var confirmedSorted: [DashMember] { members.filter { $0.status == .confirmed }.sorted { $0.timeLabel > $1.timeLabel } }
    func member(_ id: String) -> DashMember? { members.first { $0.id == id } }
}

struct FamilyRef: Identifiable, Equatable {
    let id: String, name: String, roleLabel: String, memberCount: Int
}

/// The family dashboard. Server data only (`attach`); starts empty. DEBUG `-fhDemo` and tests can switch on `demoData`.
@MainActor @Observable
final class FamilyStore {
    #if DEBUG
    /// Demo tables (DEBUG only). Off by default: a store without a server shows an empty dashboard.
    var demoData = false
    private static let today: [String: (String, String, MemberStatus)] = [
        "ba": ("Hôm nay có khỏe không?", "08:05", .confirmed),   // i18n:demo
        "kid": ("Con đã đến trường chưa?", "07:30", .overdue),   // i18n:demo
        "me": ("Bạn đã uống thuốc chưa?", "12:00", .pending),   // i18n:demo
        "teen": ("Bạn đã về nhà chưa?", "17:30", .overdue),   // i18n:demo
        "ong": ("Hôm nay có khỏe không?", "08:10", .confirmed),   // i18n:demo
        "cu": ("Hôm nay có khỏe không?", "08:00", .confirmed),   // i18n:demo
    ]
    private static let lateBy = ["kid": 130, "teen": 45]
    private static let roles = ["nguyen": "owner", "ngoai": "member"]   // keys, translated where shown
    #endif

    /// Reminder state per member id, so it survives leaving and re-opening the screen.
    private(set) var reminders: [String: Reminder] = [:]
    /// How many reminders were really sent (a repeat tap while sending must not add one).
    private(set) var sentCount = 0
    var offline = false
    // Live (server) mode. Off = the in-memory demo data above.
    private(set) var isLive = false
    private(set) var loadState = SrvState.idle
    private(set) var liveOverview: FamilyOverview?
    private var liveFamilies: [FamilyRef] = []
    private var overviewApi: FamilyOverviewAPI?
    private var loading = false
    private let latency: Duration   // DEBUG demo only
    private let clock: () -> Date

    init(latency: Duration = .milliseconds(400), demo: Bool = false, clock: @escaping () -> Date = Date.init) {
        self.latency = latency
        self.clock = clock
        #if DEBUG
        demoData = demo
        #endif
    }

    /// Views call this with `env.api`. Live mode shows only server data (never the demo family).
    func attach(api: APIClient, live: Bool = APIConfig.live) {
        guard live, !isLive else { return }
        isLive = true
        overviewApi = FamilyOverviewAPI(api: api)
    }

    /// Single flight. Keeps the last good overview when the refresh fails, so the screen can say "last updated at".
    func load(_ selected: String) async {
        guard let overviewApi, !loading else { return }
        loading = true; defer { loading = false }
        if liveOverview == nil { loadState = .loading }
        do {
            liveOverview = try await overviewApi.overview(selected, now: clock())
            loadState = .ready
        } catch { loadState = SrvState(error) }
    }

    /// Detail screens opened from outside (deep link) need data too: load once if nothing is cached yet.
    func loadIfNeeded(_ selected: String) async { if isLive && liveOverview == nil { await load(selected) } }

    func loadFamilies() async {
        guard let overviewApi else { return }
        do { liveFamilies = try await overviewApi.families() } catch { loadState = SrvState(error) }
    }

    var families: [FamilyRef] {
        if isLive { return liveFamilies }
        #if DEBUG
        if demoData {
            return Demo.families.map { f in
                FamilyRef(id: f.id, name: f.name, roleLabel: Self.roles[f.id] ?? "member",
                          memberCount: Demo.roster.filter { $0.familyId == f.id }.count)
            }
        }
        #endif
        return []
    }

    /// True when `overview` holds real (server, or DEBUG demo) numbers, not the empty placeholder.
    var hasData: Bool {
        if isLive { return liveOverview != nil }
        #if DEBUG
        return demoData
        #else
        return false
        #endif
    }

    func overview(_ familyId: String) -> FamilyOverview {
        if isLive { return liveOverview ?? FamilyOverview(id: "", name: "", members: [], updatedAt: clock()) }
        #if DEBUG
        if demoData { return demoOverview(familyId) }
        #endif
        return FamilyOverview(id: "", name: "", members: [], updatedAt: clock())
    }

    #if DEBUG
    private func demoOverview(_ familyId: String) -> FamilyOverview {
        let f = Demo.families.first { $0.id == familyId } ?? Demo.families[0]
        let members = Demo.roster.filter { $0.familyId == f.id }.map { e -> DashMember in
            let t = Self.today[e.id]
            return DashMember(id: e.id, name: e.name, question: t?.0 ?? tr("no_check_in_routine"), timeLabel: t?.1 ?? "--:--",
                                status: t?.2 ?? .pending, phone: e.phone, overdueMinutes: Self.lateBy[e.id] ?? 0)
        }
        return FamilyOverview(id: f.id, name: f.name, members: members, updatedAt: clock())
    }
    #endif

    /// Live mode: sends the reminder through the server. Returns true when the server accepted it.
    var remoteRemind: ((String) async -> Bool)?

    func reminder(_ memberId: String) -> Reminder { reminders[memberId] ?? Reminder() }

    /// One tap, in place. Repeat taps are ignored while sending; failed can be retried with one tap.
    func remind(_ memberId: String) async {
        guard reminder(memberId).state != .sending else { return }
        reminders[memberId] = Reminder(state: .sending)
        if let remoteRemind {
            let ok = await remoteRemind(memberId)
            reminders[memberId] = ok ? Reminder(state: .sent, at: clock()) : Reminder(state: .failed)
            if ok { sentCount += 1 }
            return
        }
        #if DEBUG
        if demoData {
            try? await Task.sleep(for: latency)
            if offline || !Demo.roster.contains(where: { $0.id == memberId }) {
                reminders[memberId] = Reminder(state: .failed)
            } else {
                sentCount += 1
                reminders[memberId] = Reminder(state: .sent, at: clock())
            }
            return
        }
        #endif
        reminders[memberId] = Reminder(state: .failed)   // no server: never a fake "sent"
    }
}

import Foundation
import Observation

/// What the person is asked. Question and button label are fixed per kind (mirrors Flutter `CheckKind`).
enum CheckKind: String, CaseIterable, Identifiable {
    case health, medicine, school, home, meal, work, sleep, arrival, custom
    var id: String { rawValue }
    var question: String {
        switch self {
        case .health: tr("are_you_well_today")
        case .medicine: tr("did_you_take_your")
        case .school: tr("have_you_arrived_at")
        case .home: tr("are_you_home")
        case .meal: tr("have_you_eaten")
        case .work: tr("have_you_arrived_at_work")
        case .sleep: tr("are_you_going_to")
        case .arrival: tr("have_you_arrived")
        case .custom: ""
        }
    }
    var action: String {
        switch self {
        case .health: tr("im_ok")
        case .medicine: tr("i_took_my_medicine")
        case .school: tr("im_at_school")
        case .home: tr("im_home")
        case .meal: tr("ive_eaten")
        case .work: tr("im_at_work")
        case .sleep: tr("going_to_bed")
        case .arrival: tr("ive_arrived")
        case .custom: tr("confirm")
        }
    }
    var title: String {
        switch self {
        case .health: tr("wellbeing")
        case .medicine: tr("medicine")
        case .school: tr("arrive_at_school")
        case .home: tr("home")
        case .meal: tr("meal")
        case .work: tr("arrive_at_work")
        case .sleep: tr("bedtime")
        case .arrival: tr("arrive")
        case .custom: tr("custom")
        }
    }
    var symbol: String {
        switch self {
        case .health: "heart"
        case .medicine: "pills"
        case .school: "graduationcap"
        case .home: "house"
        case .meal: "fork.knife"
        case .work: "briefcase"
        case .sleep: "moon"
        case .arrival: "mappin.and.ellipse"
        case .custom: "sparkles"
        }
    }
}

/// H05: how persistent reminders are and when a missing confirmation turns into "overdue".
struct ReminderRules: Equatable {
    var repeatEveryMin = 10   // 0 = remind once
    var overdueAfterMin = 30
    var notifyAdmins = true
    static let repeatOptions = [0, 5, 10, 15]
    static let overdueOptions = [15, 30, 60]
    static func repeatText(_ m: Int) -> String { m == 0 ? tr("remind_once_only") : tr("every_value_min", m) }
    static func overdueText(_ m: Int) -> String { tr("value_min", m) }
}

struct Schedule: Identifiable, Equatable {
    let id: String
    var familyId: String
    var memberIds: [String]
    var kind: CheckKind
    var minutes: Int              // minutes after midnight
    var weekdays: Set<Int>        // 1 = Monday ... 7 = Sunday
    var customQuestion = ""
    var rules = ReminderRules()
    var active = true
    /// Paused through the end of this day (inclusive). nil = not paused by date.
    var pausedUntil: Date?
    /// First paused day. nil = from now. A future date books the pause ahead (holiday).
    var pausedFrom: Date?
    /// Skip only the next occurrence, then carry on.
    var skipNext = false

    var question: String { kind == .custom ? customQuestion : kind.question }
    var timeLabel: String { ScheduleRules.hm(minutes) }
    var daysLabel: String { ScheduleRules.days(weekdays) }

    /// Paused schedules do not remind and never count as overdue.
    func isPaused(_ now: Date, calendar: Calendar = .current) -> Bool {
        if !active { return true }
        guard let u = pausedUntil else { return false }
        let d = calendar.startOfDay(for: now)
        let from = pausedFrom.map { calendar.startOfDay(for: $0) }
        return d <= calendar.startOfDay(for: u) && (from == nil || d >= from!)
    }

    /// Why and until when it is quiet. nil when running normally.
    func pauseLabel(_ now: Date, calendar: Calendar = .current) -> String? {
        if !active { return tr("paused_until_resumed") }
        let d = calendar.startOfDay(for: now)
        if let u = pausedUntil, d <= calendar.startOfDay(for: u) {
            let end = calendar.startOfDay(for: u)
            if let f = pausedFrom.map({ calendar.startOfDay(for: $0) }), f > d {
                return tr("paused_from_value_to", ScheduleRules.dm(f, calendar), ScheduleRules.dm(end, calendar))
            }
            return d == end ? tr("paused_today") : tr("paused_until_value", ScheduleRules.dm(end, calendar))
        }
        return skipNext ? tr("skip_next") : nil
    }

    /// Back to running: clears every kind of pause.
    func resumed() -> Schedule {
        var s = self
        s.active = true; s.pausedUntil = nil; s.pausedFrom = nil; s.skipNext = false
        return s
    }
}

enum ScheduleRules {
    /// Short name keys (translated where shown) and the full spoken names VoiceOver reads for the chips.
    static let dayNames: [(Int, String)] = [(1, "weekday_mon_short"), (2, "weekday_tue_short"), (3, "weekday_wed_short"), (4, "weekday_thu_short"), (5, "weekday_fri_short"), (6, "weekday_sat_short"), (7, "weekday_sun_short")]
    static func dayFull(_ d: Int) -> String {
        switch d {
        case 1: tr("monday"); case 2: tr("tuesday"); case 3: tr("wednesday"); case 4: tr("thursday")
        case 5: tr("friday"); case 6: tr("saturday"); default: tr("sunday")
        }
    }
    static let everyDay: Set<Int> = [1, 2, 3, 4, 5, 6, 7]
    static let weekdaysOnly: Set<Int> = [1, 2, 3, 4, 5]

    /// This weekend (Sat-Sun), or just today when today is Sunday.
    static func weekend(_ now: Date, calendar: Calendar = .current) -> (Date, Date) {
        let d = calendar.startOfDay(for: now)
        let wd = isoWeekday(d, calendar)
        if wd == 7 { return (d, d) }
        let sat = calendar.date(byAdding: .day, value: 6 - wd, to: d)!
        return (sat, calendar.date(byAdding: .day, value: 1, to: sat)!)
    }

    /// School summer break, 1 Jun - 31 Aug: this year's, or next year's once it is over.
    static func summerBreak(_ now: Date, calendar: Calendar = .current) -> (Date, Date) {
        let today = calendar.startOfDay(for: now)
        let year = calendar.component(.year, from: today)
        let end = calendar.date(from: DateComponents(year: year, month: 8, day: 31))!
        let y = end < today ? year + 1 : year
        return (calendar.date(from: DateComponents(year: y, month: 6, day: 1))!,
                calendar.date(from: DateComponents(year: y, month: 8, day: 31))!)
    }

    /// 1 = Monday ... 7 = Sunday.
    static func isoWeekday(_ d: Date, _ calendar: Calendar = .current) -> Int {
        (calendar.component(.weekday, from: d) + 5) % 7 + 1
    }

    static func hm(_ m: Int) -> String { String(format: "%02d:%02d", m / 60, m % 60) }
    static func dm(_ d: Date, _ calendar: Calendar = .current) -> String {
        String(format: "%02d/%02d", calendar.component(.day, from: d), calendar.component(.month, from: d))
    }

    static func days(_ d: Set<Int>) -> String {
        if d.count == 7 { return tr("every_day") }
        if d.count == 5 && d.isSuperset(of: weekdaysOnly) { return tr("mon_fri") }
        let names = Dictionary(uniqueKeysWithValues: dayNames)
        return d.sorted().compactMap { names[$0].map(L) }.joined(separator: ", ")
    }

    static func members(_ ids: [String]) -> String? { ids.isEmpty ? tr("pick_at_least_one_person") : nil }
    static func question(_ k: CheckKind, _ custom: String) -> String? {
        k == .custom && custom.trimmingCharacters(in: .whitespacesAndNewlines).count < 3 ? tr("enter_question_at_least") : nil
    }
    static func weekdays(_ d: Set<Int>) -> String? { d.isEmpty ? tr("pick_at_least_one") : nil }
}

/// The editor edits one draft. `editingId` is empty when creating.
struct ScheduleDraft {
    var editingId = ""
    var memberIds: [String] = []
    var kind = CheckKind.health
    var customQuestion = ""
    var minutes = 480
    var weekdays = ScheduleRules.everyDay
    var rules = ReminderRules()

    init() {}
    init(_ s: Schedule) {
        editingId = s.id; memberIds = s.memberIds; kind = s.kind; customQuestion = s.customQuestion
        minutes = s.minutes; weekdays = s.weekdays; rules = s.rules
    }

    /// Same content: used to tell whether there are unsaved changes (member order and custom-question padding ignored).
    func sameAs(_ o: ScheduleDraft) -> Bool {
        editingId == o.editingId && kind == o.kind
            && customQuestion.trimmingCharacters(in: .whitespacesAndNewlines) == o.customQuestion.trimmingCharacters(in: .whitespacesAndNewlines)
            && minutes == o.minutes && Set(memberIds) == Set(o.memberIds) && memberIds.count == o.memberIds.count
            && weekdays == o.weekdays && rules == o.rules
    }

    /// First validation message, nil when the draft can be saved.
    var error: String? {
        ScheduleRules.members(memberIds) ?? ScheduleRules.question(kind, customQuestion) ?? ScheduleRules.weekdays(weekdays)
    }

    mutating func toggleMember(_ id: String) {
        if let i = memberIds.firstIndex(of: id) { memberIds.remove(at: i) } else { memberIds.append(id) }
    }
    mutating func toggleDay(_ d: Int) {
        if weekdays.contains(d) { weekdays.remove(d) } else { weekdays.insert(d) }
    }
}

enum ScheduleFilter: String, CaseIterable, Identifiable {
    case all, active, paused
    var id: String { rawValue }
    var title: String { switch self { case .all: tr("all"); case .active: tr("running"); case .paused: tr("pause") } }
}

/// The routines list. Server data only (`attach`); starts empty. In-memory demo actions exist in DEBUG builds only.
@MainActor @Observable
final class SchedulesStore {
    private(set) var items: [Schedule]
    var filter = ScheduleFilter.all
    /// Which routine the right pane shows on a wide layout.
    var selectedId: String?
    var now: () -> Date = { Date() }
    /// Short message shown in place on the list (saved, deleted + undo).
    struct Notice: Equatable { let id = UUID(); var text: String; var undo: Schedule? }
    var notice: Notice?
    private var counter = 0
    // Live (server) mode. Off = the in-memory demo data.
    private(set) var isLive = false
    private(set) var loadState = SrvState.idle
    /// Routines with a server call in flight (single flight: a second tap is ignored).
    private(set) var busy: Set<String> = []
    private(set) var saving = false
    /// Why the last save did not go through. Shown in the editor; the editor stays open.
    var saveError: String?
    private var server: SchedulesAPI?
    private var roster: [RosterEntry] = []
    private var loading = false

    init(items: [Schedule] = []) { self.items = items }

    /// Without a server (Release): nothing can be changed. Said honestly, never a fake success.
    private func noServer() { post(tr("could_not_reach_server") + " " + tr("nothing_was_changed")) }

    #if DEBUG
    func seedDemo() { items = Self.demo }
    static let demo: [Schedule] = [
        Schedule(id: "s1", familyId: "nguyen", memberIds: ["ba"], kind: .health, minutes: 480, weekdays: ScheduleRules.everyDay),
        Schedule(id: "s2", familyId: "nguyen", memberIds: ["kid"], kind: .school, minutes: 450, weekdays: ScheduleRules.weekdaysOnly),
        Schedule(id: "s3", familyId: "nguyen", memberIds: ["me"], kind: .medicine, minutes: 720, weekdays: ScheduleRules.everyDay),
        Schedule(id: "s4", familyId: "nguyen", memberIds: ["teen"], kind: .home, minutes: 1050, weekdays: ScheduleRules.weekdaysOnly),
        Schedule(id: "s5", familyId: "nguyen", memberIds: ["ong"], kind: .health, minutes: 490, weekdays: ScheduleRules.everyDay),
    ]
    #endif

    /// Views call this with `env.api`. Live mode shows only server data (never the demo routines).
    func attach(api: APIClient, live: Bool = APIConfig.live) {
        guard live, !isLive else { return }
        isLive = true; server = SchedulesAPI(api: api); items = []
    }

    /// Single flight. On failure the last good list stays and `loadState` says why.
    func load(_ selected: String) async {
        guard let server, !loading else { return }
        loading = true; defer { loading = false }
        if items.isEmpty { loadState = .loading }
        do {
            let r = try await server.list(selected)
            roster = try await SrvFamily.members(server.api, r.familyId)
            items = r.items; loadState = .ready
        } catch { loadState = SrvState(error) }
    }

    func loadIfNeeded(_ selected: String) async { if isLive && loadState == .idle { await load(selected) } }

    /// Who can receive a routine.
    func choices(familyId: String) -> [RosterEntry] {
        #if DEBUG
        if !isLive { return Demo.roster.filter { $0.familyId == familyId } }
        #endif
        return roster
    }

    func schedules(familyId: String) -> [Schedule] {
        // Live: the loaded list is already the one family's.
        items.filter { isLive || $0.familyId == familyId }.sorted { $0.minutes < $1.minutes }
    }
    func filtered(familyId: String) -> [Schedule] {
        let n = now()
        let all = schedules(familyId: familyId)
        switch filter {
        case .all: return all
        case .active: return all.filter { !$0.isPaused(n) }
        case .paused: return all.filter { $0.isPaused(n) }
        }
    }
    func byId(_ id: String) -> Schedule? { items.first { $0.id == id } }

    func names(_ ids: [String]) -> String {
        #if DEBUG
        let people = isLive ? roster : Demo.roster
        #else
        let people = roster
        #endif
        return ids.map { id in people.first { $0.id == id }?.name ?? "?" }.joined(separator: ", ")
    }

    private func apply(_ id: String, _ f: (inout Schedule) -> Void) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        f(&items[i])
    }

    /// One tap pause/resume. Resuming clears date pauses and skip too. Idempotent.
    func setActive(_ id: String, _ active: Bool) {
        if isLive { Task { await liveSetActive(id, active) }; return }
        #if DEBUG
        guard let s = byId(id) else { return }
        if active { apply(id) { $0 = s.resumed() } } else { apply(id) { $0.active = false } }
        A11y.announce(active ? tr("a11y_routine_resumed") : tr("a11y_routine_paused"))
        #else
        noServer()
        #endif
    }

    /// Tells VoiceOver the new pause state of one routine ("Tạm dừng hôm nay") after a change in place.
    private func announcePause(_ id: String) {
        if let l = byId(id)?.pauseLabel(now()) { A11y.announce(l) } else { A11y.announce(tr("a11y_routine_resumed")) }
    }

    /// Shows a short message on the list and speaks it.
    private func post(_ text: String, undo: Schedule? = nil) {
        notice = Notice(text: text, undo: undo)
        A11y.announce(text)
    }

    /// Pause for `days` calendar days including today (1 = today only).
    func pauseDays(_ id: String, _ days: Int) {
        let cal = Calendar.current
        if isLive { Task { await livePause(id, through: cal.date(byAdding: .day, value: days - 1, to: cal.startOfDay(for: now()))!) }; return }
        #if DEBUG
        let end = cal.date(byAdding: .day, value: days - 1, to: cal.startOfDay(for: now()))!
        apply(id) { $0.pausedUntil = end }
        announcePause(id)
        #else
        noServer()
        #endif
    }
    func pauseRange(_ id: String, from: Date, to: Date) {
        if isLive {
            // The server pauses from now. A pause booked for later is not supported, so say so instead of pretending.
            if Calendar.current.startOfDay(for: from) > Calendar.current.startOfDay(for: now()) {
                post(tr("server_cannot_schedule_pause"))
            } else { Task { await livePause(id, through: to) } }
            return
        }
        #if DEBUG
        apply(id) { $0.pausedFrom = from; $0.pausedUntil = to }
        announcePause(id)
        #else
        noServer()
        #endif
    }
    func skipNext(_ id: String) {
        if isLive { post(tr("server_cannot_skip_single")); return }
        #if DEBUG
        apply(id) { $0.skipNext = true }
        announcePause(id)
        #else
        noServer()
        #endif
    }

    // MARK: Live actions. State changes only after the server accepted; failures say so and change nothing.

    func liveSetActive(_ id: String, _ active: Bool) async { await run(id) { try await (active ? $0.resume(id) : $0.stop(id)) } }
    func livePause(_ id: String, through lastDay: Date) async { await run(id) { try await $0.pause(id, through: lastDay) } }

    private func run(_ id: String, _ work: (SchedulesAPI) async throws -> Schedule) async {
        guard let server, !busy.contains(id) else { return }
        busy.insert(id); defer { busy.remove(id) }
        do { replace(try await work(server)); announcePause(id) } catch { fail(error) }
    }
    private func replace(_ s: Schedule) {
        if let i = items.firstIndex(where: { $0.id == s.id }) { items[i] = s } else { items.append(s) }
    }
    private func fail(_ e: Error) {
        post(L(SrvState(e).message ?? tr("could_not_do_that")) + " " + tr("nothing_was_changed"))
    }

    /// The editor's Save. Demo: in memory. Live: creates (one routine per person) or updates on the server; false = not saved.
    func submit(_ d: ScheduleDraft, familyId: String) async -> Bool {
        guard isLive, let server else {
            #if DEBUG
            return save(d, familyId: familyId) != nil
            #else
            saveError = tr("could_not_reach_server") + " " + tr("nothing_was_saved")
            return false
            #endif
        }
        guard d.error == nil, !saving else { return false }
        saving = true; saveError = nil; defer { saving = false }
        do {
            let out = try await server.save(d, selected: familyId)
            out.forEach(replace)
            let kindKept = d.editingId.isEmpty || out.first?.kind == d.kind
            post(d.editingId.isEmpty ? tr("routine_created") : (kindKept ? tr("changes_saved") : tr("saved_check_in_type")))
            return true
        } catch {
            saveError = L(SrvState(error).message ?? tr("could_not_save")) + " " + tr("nothing_was_saved")
            if d.editingId.isEmpty && d.memberIds.count > 1 { await load(familyId) }   // some people may already have theirs
            return false
        }
    }

    /// Delete. Live: no undo (the server has no restore); a routine that is already gone counts as deleted.
    func delete(_ id: String) async -> Bool {
        guard isLive, let server else {
            #if DEBUG
            return remove(id) != nil
            #else
            noServer()
            return false
            #endif
        }
        guard !busy.contains(id) else { return false }
        busy.insert(id); defer { busy.remove(id) }
        do {
            do { try await server.delete(id) } catch let e as APIError where e.status == 404 {}
            items.removeAll { $0.id == id }
            if selectedId == id { selectedId = nil }
            post(tr("routine_deleted"))
            return true
        } catch { fail(error); return false }
    }

    #if DEBUG
    /// Creates (empty editingId) or updates; pause state of an existing routine is kept. Returns the saved schedule.
    @discardableResult
    func save(_ d: ScheduleDraft, familyId: String) -> Schedule? {
        guard d.error == nil else { return nil }
        let q = d.customQuestion.trimmingCharacters(in: .whitespacesAndNewlines)
        if var s = byId(d.editingId) {
            s.memberIds = d.memberIds; s.kind = d.kind; s.minutes = d.minutes; s.weekdays = d.weekdays
            s.customQuestion = q; s.rules = d.rules
            apply(s.id) { $0 = s }
            post(tr("changes_saved"))
            return s
        }
        counter += 1
        let s = Schedule(id: "n\(counter)", familyId: familyId, memberIds: d.memberIds, kind: d.kind, minutes: d.minutes,
                         weekdays: d.weekdays, customQuestion: q, rules: d.rules)
        items.append(s)
        post(tr("routine_created"))
        return s
    }

    /// Deleted schedules come back with `restore` (undo).
    func remove(_ id: String) -> Schedule? {
        guard let s = byId(id) else { return nil }
        items.removeAll { $0.id == id }
        if selectedId == id { selectedId = nil }
        post(tr("routine_deleted"), undo: s)
        return s
    }
    #endif
    func restore(_ s: Schedule) { if byId(s.id) == nil { items.append(s) }; notice = nil; A11y.announce(tr("a11y_routine_restored")) }
}

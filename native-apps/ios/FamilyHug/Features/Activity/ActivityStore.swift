import Foundation
import Observation
import SwiftUI

// MARK: Domain (mirrors features/activity/domain/activity.dart)

enum EventKind: String { case confirmed, reminderSent, overdue, sosSent, sosAcknowledged, joined, quickConfirmed }

struct Ack: Hashable { let memberId: String; let at: Date }

/// One thing that happened in a family. `at` is always server time.
struct ActivityEvent: Identifiable, Hashable {
    let id: String
    let familyId: String
    let memberId: String
    let kind: EventKind
    let at: Date
    var read = false
    var acks: [Ack] = []
    var note: String? = nil
    /// Server reference (for example the emergency request id behind an SOS event).
    var refId: String? = nil
}

/// History / inbox filter chips.
enum ActivityFilter: String, CaseIterable, Identifiable {
    case all, sos, overdue
    var id: String { rawValue }
    var title: String { switch self { case .all: tr("all"); case .sos: tr("need_help"); case .overdue: tr("overdue") } }
    func matches(_ e: ActivityEvent) -> Bool {
        switch self {
        case .all: true
        case .sos: e.kind == .sosSent || e.kind == .sosAcknowledged
        case .overdue: e.kind == .overdue
        }
    }
}

/// Server time formatting (never the phone's idea of "now" for an event). Follows the app language, not the device's.
enum FHTime {
    static var locale: Locale { Locale(identifier: LanguageStore.currentCode) }
    /// vi and en keep their fixed patterns; any other language (ja, ko, ...) uses its own locale's pattern for `template`.
    private static func format(_ d: Date, vi: String, en: String, template: String) -> String {
        let f = DateFormatter()
        f.locale = locale; f.timeZone = Calendar.current.timeZone
        switch locale.identifier {
        case "vi": f.dateFormat = vi
        case "en": f.dateFormat = en
        default: f.setLocalizedDateFormatFromTemplate(template)
        }
        return f.string(from: d)
    }
    /// vi "08:05", en "8:05 AM".
    static func hm(_ d: Date) -> String { format(d, vi: "HH:mm", en: "h:mm a", template: "jmm") }
    /// vi "06/12/2026", en "Dec 6, 2026".
    static func dmy(_ d: Date) -> String { format(d, vi: "dd/MM/yyyy", en: "MMM d, yyyy", template: "yMMMd") }
    static func dayLabel(_ d: Date, now: Date) -> String {
        let cal = Calendar.current
        let diff = cal.dateComponents([.day], from: cal.startOfDay(for: d), to: cal.startOfDay(for: now)).day ?? 0
        return diff == 0 ? tr("today") : (diff == 1 ? tr("yesterday") : dmy(d))
    }
}

enum Tone { case ok, info, late, sos, mute
    var color: Color { switch self { case .ok: Brand.success; case .info: Brand.primary; case .late: Color(light: 0x9A5B00, dark: 0xF6C85F); case .sos: Brand.emergency; case .mute: Brand.inkSecondary } }
}

/// How a reminder to one person is going (in place, never a new screen).
enum ReminderState: Equatable { case idle, sending, sent(Date), failed }
/// A single-flight action's honest state.
enum SendState: Equatable { case idle, sending, sent(Date), failed }

struct HelperInfo { let memberName: String; let locationLabel: String?; var state: SosState }

@MainActor @Observable
final class ActivityStore {
    private(set) var events: [ActivityEvent] = []
    private(set) var reminders: [String: ReminderState] = [:]
    private(set) var acking: Set<String> = []
    private(set) var sosState: SendState = .idle
    /// Nearby-helper requests the server told this device about (by emergency request id). Empty until loaded.
    private(set) var helper: [String: HelperInfo] = [:]
    private(set) var helperBusy = false
    private(set) var helperFailed = false

    // Live (server) mode. Off = the in-memory demo data.
    private(set) var isLive = false
    private(set) var loadState = SrvState.idle
    /// Outcome of the last read mark / acknowledge / remind. A failure is shown, never hidden.
    private(set) var actionState = SrvState.idle
    private(set) var ackFailed: Set<String> = []
    private(set) var notifications: [AppNotification] = []
    private(set) var notificationsState = SrvState.idle
    private var server: ActivityAPI?
    private var liveFid: String?
    private var roster: [RosterEntry] = []
    private var loading = false
    private var readPending: Set<String> = []

    var serverNow: () -> Date
    private var n = 0

    #if DEBUG
    /// Demo stand-in for the server (DEBUG `-fhDemo` and tests only): tests inject failures here.
    var transport: (_ what: String) async -> Bool

    /// `seed: true` loads the demo feed (DEBUG demo mode and tests). Default: empty.
    init(now: @escaping () -> Date = Date.init, seed: Bool = false, transport: @escaping (String) async -> Bool = { _ in
        try? await Task.sleep(for: .milliseconds(350)); return true }) {
        serverNow = now
        self.transport = transport
        if seed { seedDemo() }
    }
    #else
    init(now: @escaping () -> Date = Date.init) { serverNow = now }
    #endif

    #if DEBUG
    func seedDemo() {
        helper = ["h1": .init(memberName: "Bà Lan", locationLabel: "12 Nguyễn Trãi, tầng 3", state: .active)]   // i18n:demo
        let cal = Calendar.current, now = serverNow()
        func at(_ d: Int, _ h: Int, _ m: Int) -> Date {
            var c = cal.dateComponents([.year, .month, .day], from: now); c.day! -= d; c.hour = h; c.minute = m
            return cal.date(from: c)!
        }
        events = [
            .init(id: "e1", familyId: "nguyen", memberId: "ba", kind: .sosSent, at: at(1, 21, 12), read: true, acks: [Ack(memberId: "me", at: at(1, 21, 13))]),
            .init(id: "e2", familyId: "nguyen", memberId: "ba", kind: .confirmed, at: at(0, 8, 5)),
            .init(id: "e3", familyId: "nguyen", memberId: "ong", kind: .confirmed, at: at(0, 8, 10)),
            .init(id: "e4", familyId: "nguyen", memberId: "kid", kind: .reminderSent, at: at(0, 7, 30), read: true),
            .init(id: "e5", familyId: "nguyen", memberId: "kid", kind: .overdue, at: at(0, 8, 0)),
            .init(id: "e6", familyId: "nguyen", memberId: "teen", kind: .joined, at: at(1, 18, 40), read: true),
            .init(id: "e7", familyId: "ngoai", memberId: "cu", kind: .confirmed, at: at(0, 8, 0)),
            // Demo only: an SOS nobody has acknowledged yet, so "Tôi đã nhận tin" can be tried.
            .init(id: "e8", familyId: "nguyen", memberId: "ong", kind: .sosSent, at: at(0, 6, 55)),
        ]
        sortEvents()
    }
    #endif

    /// Views call this with `env.api`. Live mode shows only server data (never the demo events).
    func attach(api: APIClient, live: Bool = APIConfig.live) {
        guard live, !isLive else { return }
        isLive = true; server = ActivityAPI(api: api)
        events = []; helper = [:]
    }

    /// Single flight. On failure the last good feed stays and `loadState` says why.
    func load(_ selected: String) async {
        guard let server, !loading else { return }
        loading = true; defer { loading = false }
        if events.isEmpty { loadState = .loading }
        do {
            let fid = try await SrvFamily.resolve(server.api, selected)
            liveFid = fid
            roster = try await SrvFamily.members(server.api, fid)
            events = try await server.events(fid: fid); sortEvents()
            loadState = .ready
        } catch { loadState = SrvState(error) }
    }

    func loadIfNeeded(_ selected: String) async { if isLive && loadState == .idle { await load(selected) } }

    func loadNotifications() async {
        guard let server else { return }
        if notifications.isEmpty { notificationsState = .loading }
        do { notifications = try await server.notifications().items; notificationsState = .ready }
        catch { notificationsState = SrvState(error) }
    }

    var unreadNotifications: Int { notifications.filter { !$0.read }.count }

    /// Tap on a notification row: marks it read on the server, then the dot goes away.
    func markNotificationRead(_ id: String) async {
        guard let server, notifications.contains(where: { $0.id == id && !$0.read }), !readPending.contains(id) else { return }
        readPending.insert(id); defer { readPending.remove(id) }
        do { try await server.markNotificationRead(id); actionState = .ready; await loadNotifications() }
        catch { actionState = SrvState(error) }
    }

    private func sortEvents() { events.sort { $0.at > $1.at } }

    // MARK: Reads

    func event(_ id: String) -> ActivityEvent? { events.first { $0.id == id } }

    /// Admins and caregivers see the family; members see their own events and every SOS.
    func visible(familyId: String, userId: String, role: UserRole) -> [ActivityEvent] {
        events.filter { (isLive || $0.familyId == familyId) && (role.seesFamily || $0.memberId == userId || $0.kind == .sosSent) }
    }
    func unreadCount(familyId: String, userId: String, role: UserRole) -> Int {
        visible(familyId: familyId, userId: userId, role: role).filter { !$0.read }.count
    }
    func name(_ memberId: String, me: String) -> String {
        memberId == me ? tr("you") : (people(nil).first { $0.id == memberId }?.name ?? tr("member"))
    }
    func phone(_ memberId: String) -> String? { people(nil).first { $0.id == memberId }?.phone.nonEmpty }
    private func people(_ familyId: String?) -> [RosterEntry] {
        #if DEBUG
        if !isLive { return Demo.roster.filter { familyId == nil || $0.familyId == familyId } }
        #endif
        return roster
    }

    /// People late right now: their latest event is an overdue alert (a later confirmation clears it).
    func overdueMembers(familyId: String) -> [(member: RosterEntry, event: ActivityEvent)] {
        people(familyId).compactMap { m in
            guard let last = events.first(where: { $0.memberId == m.id && [.overdue, .confirmed, .quickConfirmed].contains($0.kind) }),
                  last.kind == .overdue else { return nil }
            return (m, last)
        }
    }

    // MARK: Actions

    /// Other features record what the user does (check-in, SOS) so history stays consistent.
    @discardableResult
    func record(_ kind: EventKind, familyId: String, memberId: String, note: String? = nil) -> ActivityEvent {
        n += 1
        let e = ActivityEvent(id: "n\(n)", familyId: familyId, memberId: memberId, kind: kind, at: serverNow(), read: true, note: note)
        #if DEBUG
        if !isLive { events.append(e); sortEvents() }   // live: the server creates events; they arrive on the next load
        #endif
        return e
    }

    func markRead(_ id: String) {
        if isLive { Task { await liveMarkRead([id]) }; return }
        #if DEBUG
        if let i = events.firstIndex(where: { $0.id == id }), !events[i].read { events[i].read = true }
        #endif
    }
    func markAllRead(familyId: String, userId: String, role: UserRole) {
        if isLive { Task { await liveMarkAllRead(familyId: familyId, userId: userId, role: role) }; return }
        #if DEBUG
        let ids = Set(visible(familyId: familyId, userId: userId, role: role).map(\.id))
        for i in events.indices where ids.contains(events[i].id) { events[i].read = true }
        A11y.announce(tr("a11y_all_marked_as_read"))
        #endif
    }

    /// Marks read on the server first; the dot goes away only after it accepted.
    func liveMarkRead(_ ids: [String]) async {
        guard let server, let fid = liveFid else { return }
        let todo = ids.filter { id in events.contains { $0.id == id && !$0.read } && !readPending.contains(id) }
        guard !todo.isEmpty else { return }
        readPending.formUnion(todo); defer { readPending.subtract(todo) }
        do {
            try await server.markRead(fid: fid, ids: todo)
            for i in events.indices where todo.contains(events[i].id) { events[i].read = true }
            actionState = .ready
        } catch { actionState = SrvState(error) }
    }

    /// "Đọc hết": events and the notification inbox.
    func liveMarkAllRead(familyId: String, userId: String, role: UserRole) async {
        guard let server else { return }
        await liveMarkRead(visible(familyId: familyId, userId: userId, role: role).filter { !$0.read }.map(\.id))
        do { try await server.markAllNotificationsRead(); actionState = .ready; await loadNotifications(); A11y.announce(tr("a11y_all_marked_as_read")) } catch { actionState = SrvState(error); A11y.announce(tr("a11y_could_not_mark_as")) }
    }

    /// J04: one tap, in place, idempotent. The receipt shows only after the server accepted it.
    func acknowledge(_ id: String, by me: String) async {
        guard !acking.contains(id), let e = event(id), !e.acks.contains(where: { $0.memberId == me }) else { return }
        acking.insert(id); defer { acking.remove(id) }
        if isLive {
            guard let server, let fid = liveFid else { return }
            do { try await server.acknowledge(eventId: id) } catch { ackFailed.insert(id); actionState = SrvState(error); A11y.announce(tr("not_sent_try_again")); return }
            ackFailed.remove(id); actionState = .ready; A11y.announce(tr("a11y_family_has_been_told"))
            // The receipt (who, when) is the server's: reload instead of inventing it.
            if let fresh = try? await server.events(fid: fid) { events = fresh; sortEvents() }
            return
        }
        #if DEBUG
        guard await transport("ack") else { ackFailed.insert(id); A11y.announce(tr("not_sent_try_again")); return }
        ackFailed.remove(id); A11y.announce(tr("a11y_family_has_been_told"))
        if let i = events.firstIndex(where: { $0.id == id }), !events[i].acks.contains(where: { $0.memberId == me }) {
            events[i].acks.append(Ack(memberId: me, at: serverNow())); events[i].read = true
        }
        #else
        ackFailed.insert(id); A11y.announce(tr("not_sent_try_again"))   // no server: never a fake receipt
        #endif
    }

    func reminder(_ memberId: String) -> ReminderState { reminders[memberId] ?? .idle }

    /// One tap, in place. Retry is allowed after a failure.
    func remind(_ memberId: String, familyId: String) async {
        if case .sending = reminder(memberId) { return }
        reminders[memberId] = .sending
        let who = people(nil).first { $0.id == memberId }?.name ?? tr("member")
        if isLive {
            guard let server, let fid = liveFid else { reminders[memberId] = .failed; return }
            do { reminders[memberId] = .sent(try await server.remind(fid: fid, memberId: memberId)); A11y.announce(tr("reminded_value", who)) }
            catch { reminders[memberId] = .failed; actionState = SrvState(error); A11y.announce(tr("could_not_remind_value", who)) }
            return
        }
        #if DEBUG
        if await transport("remind") {
            let e = record(.reminderSent, familyId: familyId, memberId: memberId)
            reminders[memberId] = .sent(e.at); A11y.announce(tr("reminded_value", who))
            return
        }
        #endif
        reminders[memberId] = .failed; A11y.announce(tr("could_not_remind_value", who))
    }

    /// "Cần giúp": one tap, in place. Never queued and never replayed: a failure only says so, the user taps again or calls.
    /// Live: POST /emergency/requests (same `SOSAPI.send` as Home). Success only after the server accepted it.
    func sendSos(familyId: String, me: String) async {
        if sosState == .sending { return }
        sosState = .sending
        if isLive, let server {
            do { sosState = .sent(try await SOSAPI(api: server.api).send().createdAt); A11y.announce(tr("a11y_your_family_has_been")) }
            catch { sosState = .failed; A11y.announce(tr("a11y_not_sent_call_directly")) }
            return
        }
        #if DEBUG
        if await transport("sos") {
            let e = record(.sosSent, familyId: familyId, memberId: me)
            sosState = .sent(e.at)
            // Honest: the family was told; nobody has read it yet and no emergency service was contacted.
            A11y.announce(tr("a11y_your_family_has_been"))
            return
        }
        #endif
        sosState = .failed; A11y.announce(tr("a11y_not_sent_call_directly"))
    }

    // Nearby helper (J05): who needs help, one button to say "I received it".

    /// GET /emergency/requests/{id}/helper-info: who needs help and where. Nothing is shown until the server answered.
    func loadHelper(_ id: String) async {
        guard let server else { return }
        do {
            let i = try await SOSAPI(api: server.api).helperInfo(id)
            helper[id] = HelperInfo(memberName: i.memberName, locationLabel: i.locationLabel, state: i.state)
            actionState = .ready
        } catch { actionState = SrvState(error) }
    }

    /// POST /emergency/requests/{id}/acknowledge. The receipt shows only after the server accepted it.
    func acknowledgeHelper(_ id: String) async {
        guard !helperBusy, helper[id]?.state == .active else { return }
        helperBusy = true; helperFailed = false; defer { helperBusy = false }
        if isLive, let server {
            do {
                try await SOSAPI(api: server.api).acknowledge(id)
                helper[id]?.state = .acknowledged; A11y.announce(tr("a11y_confirmed_family_knows_someone"))
            } catch { helperFailed = true; actionState = SrvState(error); A11y.announce(tr("could_not_send_confirmation")) }
            return
        }
        #if DEBUG
        if await transport("helperAck") { helper[id]?.state = .acknowledged; A11y.announce(tr("a11y_confirmed_family_knows_someone")); return }
        #endif
        helperFailed = true; A11y.announce(tr("could_not_send_confirmation"))
    }
}

/// Opens the system dialer. It never claims the call connected.
enum Dialer {
    static func url(_ phone: String) -> URL? { URL(string: "tel:\(phone.filter { $0.isNumber || $0 == "+" })") }
}

/// Human text for an event ("Bạn" when it is the signed-in user's own). Already translated.
func describe(_ e: ActivityEvent, name n: String) -> (title: String, detail: String, symbol: String, tone: Tone) {
    let t = FHTime.hm(e.at)
    switch e.kind {
    case .confirmed: return (tr("value_confirmed", n), tr("confirmed_at_value", t), "checkmark.circle", .ok)
    case .reminderSent: return (tr("reminded_value", n), tr("reminder_sent_at_value", t), "bell", .info)
    case .overdue: return (tr("value_has_not_confirmed", n), tr("past_scheduled_time_not"), "exclamationmark.triangle", .late)
    case .sosSent: return (tr("value_needs_help", n), tr("help_request_sent_at", t), "sos", .sos)
    case .sosAcknowledged: return (tr("sos_received"), tr("someone_received_it_at", t), "checkmark.circle", .ok)
    case .quickConfirmed: return (tr("value_reported_value", n, e.note.map(L) ?? tr("reported")), tr("unscheduled_report_at_value", t), "checkmark.circle", .ok)
    case .joined: return (tr("value_joined_family", n), tr("joined_at_value", t), "person.2", .mute)
    }
}

private extension String { var nonEmpty: String? { isEmpty ? nil : self } }

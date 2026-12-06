import Foundation
import Observation

/// What a person wants to be told about. SOS can never be switched off: it is the safety net.
struct MemberNotificationPrefs: Hashable {
    var reminders = true
    var overdueAlerts = true
    var sound = true
    var quietHours = false
    /// false = Peace of Mind (only exceptions and SOS). true = Stay Connected (also "X confirmed").
    var confirmations = false
    /// Not stored, not settable.
    var sosAlerts: Bool { true }
}

enum MemberNotificationKind { case reminder, overdue, confirmed, sos }

/// Single place that decides whether a notification may reach a person right now. Quiet hours 22:00-06:00, SOS always passes.
enum MemberNotificationPolicy {
    static func inQuietHours(hour: Int) -> Bool { hour >= 22 || hour < 6 }
    static func shouldNotify(_ kind: MemberNotificationKind, _ p: MemberNotificationPrefs, hour: Int) -> Bool {
        let quiet = p.quietHours && inQuietHours(hour: hour)
        switch kind {
        case .sos: return true
        case .reminder: return p.reminders && !quiet
        case .confirmed: return p.confirmations && !quiet
        case .overdue: return p.overdueAlerts && !quiet
        }
    }
}

struct MemberRecord: Identifiable, Hashable {
    let id: String
    let familyId: String
    var name: String
    var phone: String
    var role: UserRole
    var mode: UIStyle
    var prefs = MemberNotificationPrefs()
}

enum MemberRules {
    static func name(_ v: String) -> String? { v.trimmingCharacters(in: .whitespaces).count < 2 ? tr("enter_name_at_least") : nil }
    static func phone(_ v: String) -> String? {
        let t = v.trimmingCharacters(in: .whitespaces)
        return t.count == 10 && t.first == "0" && t.allSatisfy(\.isASCII) && t.allSatisfy(\.isNumber)
            ? nil : tr("phone_number_has_10")
    }
    // Computed, not stored: the text follows the language chosen now.
    static var lastAdmin: String { tr("at_least_one_admin") }
    static var removeSelf: String { tr("you_cannot_remove_yourself") }
    static var addFailed: String { tr("could_not_add_member") }

    /// True when `target` may be demoted or removed without leaving its family with no admin.
    static func canLoseAdmin(_ all: [MemberRecord], _ target: MemberRecord) -> Bool {
        target.role != .admin || all.filter { $0.familyId == target.familyId && $0.role == .admin }.count > 1
    }
}

/// A one-time sign-in code an admin makes for one person (no email, no password).
struct MemberPairCode: Equatable {
    let code: String
    let memberId: String
    let expiresAt: Date
    /// Server QR token (live); the link carries it instead of the typed code.
    var token: String? = nil
    var link: String { "familyhug://pair/\(token ?? code)" }
}

struct MemberInvite: Equatable {
    let familyName: String
    let code: String
    let expiresAt: Date
    var revoked = false
    /// Server invitation id (live): needed to revoke.
    var id: String? = nil
    var link: String { "https://familyhug.vn/join/\(code)" }
    func isDead(_ now: Date) -> Bool { revoked || expiresAt <= now }
}

/// The family's people. Server data only (`attach` + `refresh`); starts empty and never falls back to a roster.
/// In-memory demo actions (DEBUG builds only) use `Demo.roster` through `init(roster:)`.
@MainActor @Observable
final class MembersStore {
    static let pairTTL: TimeInterval = 5 * 60
    static let inviteTTL: TimeInterval = 48 * 3600

    private(set) var all: [MemberRecord]
    /// Which member the right pane shows on a wide layout.
    var selectedId: String?
    /// Last removed member, kept briefly so Undo can restore it in place.
    private(set) var removedUndo: (member: MemberRecord, index: Int)?
    /// One-line confirmation shown on the list after Add (the form has already closed).
    private(set) var notice: String?
    private(set) var pairCodes: [String: MemberPairCode] = [:]
    private(set) var devices: Set<String> = []
    private(set) var invites: [String: MemberInvite] = [:]

    @ObservationIgnored private let latency: Duration
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private var counter = 0
    @ObservationIgnored private var undoTask: Task<Void, Never>?
    @ObservationIgnored private var noticeTask: Task<Void, Never>?

    // Live server mode (set by `attach`; nil = in-memory demo).
    @ObservationIgnored private(set) var api: APIClient?
    @ObservationIgnored private weak var session: AppSession?
    private(set) var familyName = ""
    private(set) var loading = false
    private(set) var loadError: String?
    private(set) var inviteError: String?
    /// Words of the last PLAN_LIMIT_REACHED answer (server `details`: plan, max, used).
    private(set) var planLimitText: String?
    /// True while a live write is in flight: repeat taps are ignored.
    private(set) var busy = false
    @ObservationIgnored private var managedFamily: [String: String] = [:]   // managed member id -> family id
    @ObservationIgnored private var deviceIds: [String: [String]] = [:]     // member id -> device ids

    init(roster: [RosterEntry] = [], latency: Duration = .milliseconds(250), now: @escaping () -> Date = Date.init) {
        self.latency = latency
        self.now = now
        all = Self.records(roster)
    }

    /// Roles and modes of the DEBUG demo people; real people come from the server.
    private static func records(_ roster: [RosterEntry]) -> [MemberRecord] {
        #if DEBUG
        let settings: [String: (UserRole, UIStyle)] = [
            "me": (.admin, .standard), "ong": (.admin, .senior), "ba": (.member, .senior),
            "kid": (.member, .kids), "teen": (.member, .standard), "cu": (.admin, .senior),
        ]
        #else
        let settings: [String: (UserRole, UIStyle)] = [:]
        #endif
        return roster.map {
            let s = settings[$0.id] ?? (.member, .standard)
            return MemberRecord(id: $0.id, familyId: $0.familyId, name: $0.name, phone: $0.phone, role: s.0, mode: s.1)
        }
    }

    #if DEBUG
    func seedDemo() { all = Self.records(Demo.roster) }
    #endif

    /// Release (and any store without a client): a write cannot happen. Honest text, never a fake success.
    private static var noServer: String { tr("could_not_reach_server") }

    /// Server profiles without an account (children, elders paired by code). They cannot own a family.
    func isManaged(_ id: String) -> Bool { managedFamily[id] != nil }
    /// False when leaving would leave the family without an organizer (the server also refuses: LAST_ORGANIZER).
    func canLeave(_ id: String) -> Bool { member(id).map { MemberRules.canLoseAdmin(all, $0) } ?? true }
    func members(of familyId: String) -> [MemberRecord] { all.filter { $0.familyId == familyId } }
    func member(_ id: String) -> MemberRecord? { all.first { $0.id == id } }
    private func update(_ id: String, _ change: (inout MemberRecord) -> Void) {
        if let i = all.firstIndex(where: { $0.id == id }) { change(&all[i]) }
    }

    #if DEBUG
    /// G04. Never leaves the family without an admin. Returns an error text, or nil when it worked.
    func setRole(_ id: String, _ role: UserRole) -> String? {
        guard let m = member(id), m.role != role else { return nil }
        if role != .admin && !MemberRules.canLoseAdmin(all, m) { return MemberRules.lastAdmin }
        update(id) { $0.role = role }
        return nil
    }
    #endif

    func setPrefs(_ id: String, _ p: MemberNotificationPrefs) { update(id) { $0.prefs = p } }
    func setMode(_ id: String, _ mode: UIStyle) { update(id) { $0.mode = mode } }

    /// G03. Waits for the (demo) server before the member appears.
    func add(familyId: String, name: String, phone: String, role: UserRole, mode: UIStyle) async -> Result<MemberRecord, MemberFailure> {
        if MemberRules.name(name) != nil || MemberRules.phone(phone) != nil { return .failure(.invalid) }
        if let api { return await addLive(api, name: name, phone: phone, role: role, mode: mode) }
        #if DEBUG
        try? await Task.sleep(for: latency)
        counter += 1
        let m = MemberRecord(id: "m\(counter)", familyId: familyId, name: name.trimmingCharacters(in: .whitespaces),
                             phone: phone.trimmingCharacters(in: .whitespaces), role: role, mode: mode)
        all.append(m)
        return .success(m)
        #else
        return .failure(.message(Self.noServer))
        #endif
    }

    #if DEBUG
    /// Remove with undo. `currentUserId` cannot remove themselves; the last admin cannot be removed.
    func remove(_ id: String, currentUserId: String) -> String? {
        guard let i = all.firstIndex(where: { $0.id == id }) else { return nil }
        if id == currentUserId { return MemberRules.removeSelf }
        if !MemberRules.canLoseAdmin(all, all[i]) { return MemberRules.lastAdmin }
        let m = all.remove(at: i)
        removedUndo = (m, i)
        A11y.announce(tr("value_removed", m.name))
        devices.remove(id); pairCodes[id] = nil
        if selectedId == id { selectedId = nil }
        undoTask?.cancel()
        undoTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(8))
            if !Task.isCancelled { self?.removedUndo = nil }
        }
        return nil
    }
    #endif

    func flash(_ text: String) {
        notice = text
        A11y.announce(text)
        noticeTask?.cancel()
        noticeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { self?.notice = nil }
        }
    }

    func undoRemove() {
        guard let r = removedUndo else { return }
        all.insert(r.member, at: min(r.index, all.count))
        removedUndo = nil; undoTask?.cancel()
    }

    // MARK: Pairing (one device per account; the real server must repeat all of this)

    #if DEBUG
    func issuePairCode(for id: String) -> MemberPairCode {
        var code: String
        repeat { code = String(Int.random(in: 100_000...999_999)) } while pairCodes.values.contains { $0.code == code }
        let c = MemberPairCode(code: code, memberId: id, expiresAt: now().addingTimeInterval(Self.pairTTL))
        pairCodes[id] = c
        return c
    }
    #endif
    func hasDevice(_ id: String) -> Bool { devices.contains(id) }
    #if DEBUG
    /// Demo hook: the person signed in with a code.
    func claim(_ code: String) -> String? {
        guard let c = pairCodes.values.first(where: { $0.code == code && $0.expiresAt > now() }) else { return nil }
        pairCodes[c.memberId] = nil; devices.insert(c.memberId)
        return c.memberId
    }
    /// Lost phone: sign the person out everywhere.
    func revokeDevice(_ id: String) { devices.remove(id); pairCodes[id] = nil }
    #endif

    // MARK: Invite for an existing family (created on first open)

    #if DEBUG
    func invite(for family: Family) -> MemberInvite {
        if let i = invites[family.id] { return i }
        return renewInvite(for: family)
    }
    @discardableResult func renewInvite(for family: Family) -> MemberInvite {
        let letters = Array("ABCDEFGHJKMNPQRSTUVWXYZ23456789")
        let code = String((0..<8).map { _ in letters.randomElement()! })
        let i = MemberInvite(familyName: family.name, code: code, expiresAt: now().addingTimeInterval(Self.inviteTTL))
        invites[family.id] = i
        return i
    }
    func revokeInvite(familyId: String) { invites[familyId]?.revoked = true }
    #endif
}

enum MemberFailure: Error {
    case invalid, server, adultNeedsInvite, planLimit
    case message(String)
    var text: String {
        switch self {
        case .invalid: tr("check_name_and_phone")
        case .server: MemberRules.addFailed
        case .planLimit: tr("your_current_plan_has")
        case .adultNeedsInvite: tr("adults_join_with_invite")
        case .message(let m): L(m)
        }
    }
}

// MARK: - Live server (docs/api/openapi.yaml). Mirrors `HttpMembersRepository` plus remind, pairing, invitations, leave, transfer.

extension MembersStore {
    func attach(api: APIClient, session: AppSession) { self.api = api; self.session = session }
    func bind(_ env: AppEnvironment) { if env.live && api == nil { attach(api: env.api, session: env.session) } }

    private func theme(_ m: UIStyle) -> String { m.rawValue }
    private func style(_ t: String?) -> UIStyle { UIStyle(rawValue: t ?? "") ?? .standard }

    /// The family the screens show: the selected id when it is a server id, else the user's first family.
    private func family(_ api: APIClient) async throws -> (id: String, name: String) {
        let list = try await FamilyResolver.shared.families(api)
        guard let f = list.first(where: { $0.id == session?.familyId }) ?? list.first else { throw APIError(status: 404, kind: .notFound) }
        if session?.familyId != f.id { session?.familyId = f.id }
        familyName = f.name
        return (f.id, f.name)
    }
    private func fid(_ api: APIClient) async throws -> String { try await family(api).id }

    private func managed(_ m: JSON, fid: String, old: [String: MemberRecord]) -> MemberRecord? {
        guard let id = m["id"] as? String, let n = m["display_name"] as? String else { return nil }
        managedFamily[id] = fid
        var r = MemberRecord(id: id, familyId: fid, name: n, phone: m["phone"] as? String ?? "", role: .member, mode: style(m["theme"] as? String))
        if let p = old[id]?.prefs { r.prefs = p }
        return r
    }

    /// GET adults + managed members; replaces the list. Prefs are kept in the app only (not stored on the server).
    func refresh() async {
        guard let api, !loading else { return }
        loading = true; loadError = nil
        defer { loading = false }
        do {
            let f = try await family(api)
            if session?.userId == "me", let me = try await AuthAPI.me(api) { session?.userId = me.id }
            let adults = APIClient.items(try await api.get("/families/\(f.id)/adults"), key: "adults")
            let ms = APIClient.items(try await api.get("/families/\(f.id)/members"), key: "members")
            let old = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            managedFamily = [:]
            all = adults.compactMap { a in
                guard let id = a["account_id"] as? String, let n = a["display_name"] as? String else { return nil }
                var r = MemberRecord(id: id, familyId: f.id, name: n, phone: "", role: ServerRole.userRole(a["role"] as? String), mode: old[id]?.mode ?? .standard)
                if let p = old[id]?.prefs { r.prefs = p }
                return r
            } + ms.compactMap { managed($0, fid: f.id, old: old) }
        } catch { loadError = APIText.message(error) }
    }

    func addLive(_ api: APIClient, name: String, phone: String, role: UserRole, mode: UIStyle) async -> Result<MemberRecord, MemberFailure> {
        // Adults join through an invitation; only managed profiles are created here.
        if role != .member { return .failure(.adultNeedsInvite) }
        guard !busy else { return .failure(.message(tr("working_please_wait_moment"))) }
        busy = true; defer { busy = false }
        do {
            let f = try await fid(api)
            let j = try await api.post("/families/\(f)/members", body: ["display_name": name.trimmingCharacters(in: .whitespaces), "theme": theme(mode),
                                                                      "phone": phone.trimmingCharacters(in: .whitespaces)])
            guard let m = managed(j ?? [:], fid: f, old: [:]) else { throw APIError(status: 201, kind: .badResponse) }
            all.append(m)
            return .success(m)
        } catch {
            if let e = error as? APIError, e.kind == .planLimitReached { planLimitText = PlanLimitText.text(e.details); return .failure(.planLimit) }
            return .failure(.message(APIText.message(error)))
        }
    }

    /// Role change. Live: an adult's role only changes by transferring ownership; managed profiles have no role.
    func changeRole(_ id: String, _ role: UserRole) async -> String? {
        guard let api else {
            #if DEBUG
            return setRole(id, role)
            #else
            return Self.noServer
            #endif
        }
        guard let m = member(id), m.role != role else { return nil }
        if managedFamily[id] != nil { return tr("this_profile_has_no") }
        guard role == .admin else { return tr("adults_role_only_changes") }
        return await transferOwnership(to: id, api: api)
    }

    func transferOwnership(to accountId: String) async -> String? {
        guard let api else { return Self.noServer }
        return await transferOwnership(to: accountId, api: api)
    }
    private func transferOwnership(to accountId: String, api: APIClient) async -> String? {
        guard !busy else { return nil }
        busy = true
        do {
            let f = try await fid(api)
            try await api.post("/families/\(f)/transfer", body: ["account_id": accountId])
            busy = false
            session?.role = .caregiver
            await refresh()
            return nil
        } catch { busy = false; return APIText.message(error) }
    }

    /// Style of one person. Managed members are saved on the server first; the screen updates only after it accepted.
    func changeMode(_ id: String, _ mode: UIStyle) async -> String? {
        guard let api, let f = managedFamily[id] else { setMode(id, mode); return nil }   // adults: app-only preference (no server field)
        guard !busy else { return nil }
        busy = true; defer { busy = false }
        do { try await api.patch("/families/\(f)/members/\(id)", body: ["theme": theme(mode)]); setMode(id, mode); return nil }
        catch { return APIText.message(error) }
    }

    /// Edit name/phone of a managed member (PATCH). Returns an error text, nil when saved.
    func saveProfile(_ id: String, name: String, phone: String) async -> String? {
        guard let api else { return Self.noServer }
        guard let f = managedFamily[id] else { return nil }   // adults edit their own name in Profile (PATCH /me)
        guard !busy else { return nil }
        busy = true; defer { busy = false }
        do {
            try await api.patch("/families/\(f)/members/\(id)", body: ["display_name": name, "phone": phone])
            update(id) { $0.name = name; $0.phone = phone }
            return nil
        } catch { return APIText.message(error) }
    }

    /// Remove (live: managed members only, DELETE; no undo once the server deleted it). Demo: `remove`.
    func removeMember(_ id: String, currentUserId: String) async -> String? {
        guard let api else {
            #if DEBUG
            return remove(id, currentUserId: currentUserId)
            #else
            return Self.noServer
            #endif
        }
        if id == currentUserId { return MemberRules.removeSelf }
        guard let f = managedFamily[id] else { return tr("adults_leave_on_their") }
        guard !busy else { return nil }
        busy = true; defer { busy = false }
        do {
            try await api.delete("/families/\(f)/members/\(id)")
            let name = member(id)?.name ?? ""
            all.removeAll { $0.id == id }; managedFamily[id] = nil; deviceIds[id] = nil; pairCodes[id] = nil
            if selectedId == id { selectedId = nil }
            flash(tr("value_removed", name))
            return nil
        } catch { return APIText.message(error) }
    }

    /// Remind now (push). Idempotent on the server per 5-minute window, so a retry is safe. nil = sent.
    func remind(_ id: String) async -> String? {
        guard let api else { return Self.noServer }
        guard !busy else { return nil }
        busy = true; defer { busy = false }
        do {
            let f = try await fid(api)
            try await api.post("/families/\(f)/members/\(id)/remind")
            return nil
        } catch { return APIText.message(error) }
    }

    /// Leave the family you are in. The last organizer must transfer first (LAST_ORGANIZER).
    func leaveFamily() async -> String? {
        guard let api, let session else { return Self.noServer }
        guard !busy else { return nil }
        busy = true; defer { busy = false }
        do {
            let f = try await fid(api)
            try await api.post("/families/\(f)/leave")
            FamilyResolver.shared.reset()
            all = []; managedFamily = [:]
            session.role = .member; session.hasFamily = false
            return nil
        } catch { return APIText.message(error) }
    }

    // MARK: Pairing

    /// New one-time code for one person (POST .../pairing). Secrets are shown once.
    func makePairCode(for id: String) async -> String? {
        guard let api else {
            #if DEBUG
            _ = issuePairCode(for: id); return nil
            #else
            return Self.noServer
            #endif
        }
        guard !busy else { return nil }
        busy = true; defer { busy = false }
        do {
            let f = try await fid(api)
            let j = try await api.post("/families/\(f)/members/\(id)/pairing", body: ["replace_devices": false])
            guard let code = j?["manual_code"] as? String, let exp = ServerDate.parse(j?["expires_at"] as? String) else { throw APIError(status: 201, kind: .badResponse) }
            pairCodes[id] = MemberPairCode(code: code, memberId: id, expiresAt: exp, token: j?["qr_token"] as? String)
            return nil
        } catch { return APIText.message(error) }
    }

    /// Which people have a paired device (admin only; other roles just see none).
    func loadDevices() async {
        guard let api, let f = try? await fid(api), let j = try? await api.get("/families/\(f)/devices") else { return }
        var ids: [String: [String]] = [:]
        for d in APIClient.items(j, key: "devices") { if let m = d["member_id"] as? String, let i = d["id"] as? String { ids[m, default: []].append(i) } }
        deviceIds = ids; devices = Set(ids.keys)
    }

    /// Sign the person out on every device (DELETE /devices/{id}).
    func revokeDeviceAsync(_ id: String) async -> String? {
        guard let api else {
            #if DEBUG
            revokeDevice(id); return nil
            #else
            return Self.noServer
            #endif
        }
        guard !busy else { return nil }
        busy = true; defer { busy = false }
        do {
            for d in deviceIds[id] ?? [] { try await api.delete("/devices/\(d)") }
            deviceIds[id] = nil; devices.remove(id); pairCodes[id] = nil
            return nil
        } catch { return APIText.message(error) }
    }

    // MARK: Adult invitation (POST /families/{id}/invitations, role caregiver)

    private func createInvite(_ api: APIClient) async {
        do {
            let f = try await family(api)
            let j = try await api.post("/families/\(f.id)/invitations", body: ["role": "caregiver"])
            guard let code = j?["code"] as? String, let exp = ServerDate.parse(j?["expires_at"] as? String) else { throw APIError(status: 201, kind: .badResponse) }
            invites[f.id] = MemberInvite(familyName: f.name, code: code, expiresAt: exp, id: j?["id"] as? String)
            inviteError = nil
        } catch { inviteError = APIText.message(error) }
    }

    /// Created on first open; reused while alive (the server cannot list old invitations).
    func ensureInvite() async {
        guard let api, !busy else { return }
        if let i = invites[session?.familyId ?? ""], !i.isDead(now()) { return }
        busy = true; defer { busy = false }
        await createInvite(api)
    }

    func renewInviteAsync(for family: Family) async {
        guard let api else {
            #if DEBUG
            renewInvite(for: family)
            #endif
            return
        }
        guard !busy else { return }
        busy = true; defer { busy = false }
        if let id = invites[family.id]?.id, !(invites[family.id]?.revoked ?? true) { try? await api.delete("/invitations/\(id)") }
        await createInvite(api)
    }

    func revokeInviteAsync(familyId: String) async {
        guard let api else {
            #if DEBUG
            revokeInvite(familyId: familyId)
            #endif
            return
        }
        guard !busy, let id = invites[familyId]?.id else { return }
        busy = true; defer { busy = false }
        do { try await api.delete("/invitations/\(id)"); invites[familyId]?.revoked = true; inviteError = nil }
        catch { inviteError = APIText.message(error) }
    }
}

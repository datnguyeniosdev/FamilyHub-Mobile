import Foundation
import Observation

struct FamilyInvite: Equatable {
    var familyName: String
    var code: String
    var expiresAt: Date
    var revoked = false
    /// Server ids (live only): needed to revoke or renew.
    var id: String? = nil
    var familyId: String? = nil
    var link: String { "https://familyhug.vn/join/\(code)" }
}

struct FamilyPreview: Equatable { let name: String, memberCount: Int, adminName: String }

enum JoinFailure: Error { case expired, notFound }

enum SetupRules {
    static func familyName(_ v: String) -> String? {
        let t = v.trimmingCharacters(in: .whitespaces)
        if t.count < 2 { return tr("name_family_at_least") }
        if t.count > 40 { return tr("name_can_be_at") }
        return nil
    }
    static func normalizeCode(_ v: String) -> String {
        v.uppercased().filter { !$0.isWhitespace && $0 != "-" }
    }
    static func personName(_ v: String) -> String? {
        v.trimmingCharacters(in: .whitespaces).count < 2 ? tr("enter_name_at_least_2") : nil
    }
}

/// In-memory create / join (mirrors `InMemoryFamilySetupRepository`). Demo codes: NGUYEN24 valid, HETHAN01 expired.
@MainActor @Observable
final class SetupStore {
    var busy = false
    var invite: FamilyInvite?
    var preview: FamilyPreview?
    var error: String?
    /// True when joining (becomes member); false when creating (becomes admin).
    var joining = false
    var now: () -> Date = { Date() }
    #if DEBUG
    var latency: Duration = .milliseconds(400)
    private var created: [String: FamilyInvite] = [:]
    #endif
    /// Live: role the invitation carried when joined, and a family already created whose invitation failed (retry must not duplicate it).
    private var joinedRole: UserRole?
    private var pendingFamily: (id: String, name: String)?

    init() {}

    @ObservationIgnored private(set) var api: APIClient?
    @ObservationIgnored private weak var session: AppSession?
    func attach(api: APIClient, session: AppSession) { self.api = api; self.session = session }
    func bind(_ env: AppEnvironment) { if env.live && api == nil { attach(api: env.api, session: env.session) } }

    private func makeInvite(from j: JSON?, name: String, familyId: String) throws -> FamilyInvite {
        guard let code = j?["code"] as? String, let id = j?["id"] as? String, let exp = ServerDate.parse(j?["expires_at"] as? String)
        else { throw APIError(status: 200, kind: .badResponse) }
        return FamilyInvite(familyName: name, code: code, expiresAt: exp, id: id, familyId: familyId)
    }
    private func newInvite(_ api: APIClient, name: String, familyId: String) async throws -> FamilyInvite {
        try makeInvite(from: try await api.post("/families/\(familyId)/invitations", body: ["role": "caregiver"]), name: name, familyId: familyId)
    }

    func clearError() { error = nil }
    /// No server client: honest failure (Release). Never a fake invite or a fake join.
    private func noServer() -> Bool { error = tr("could_not_reach_server"); return false }

    func create(_ name: String) async -> Bool {
        guard !busy else { return false }
        busy = true; joining = false; error = nil
        if let api { defer { busy = false }; return await createLive(api, name) }
        #if DEBUG
        try? await Task.sleep(for: latency)
        let n = name.trimmingCharacters(in: .whitespaces)
        // Deterministic per name (String.hashValue changes every launch).
        let code = "HUG\(10000 + n.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) % 90000 })"
        let inv = FamilyInvite(familyName: n, code: code, expiresAt: now().addingTimeInterval(48 * 3600))
        created[code] = inv; invite = inv; busy = false
        return true
        #else
        busy = false
        return noServer()
        #endif
    }

    /// POST /families, then POST /families/{id}/invitations (caregiver).
    private func createLive(_ api: APIClient, _ name: String) async -> Bool {
        let n = name.trimmingCharacters(in: .whitespaces)
        do {
            var fam = pendingFamily
            if fam == nil || fam?.name != n {
                let f = try await api.post("/families", body: ["name": n])
                guard let id = f?["id"] as? String else { throw APIError(status: 200, kind: .badResponse) }
                fam = (id, f?["name"] as? String ?? n)
                pendingFamily = fam
                FamilyResolver.shared.reset()
                session?.familyId = id
            }
            invite = try await newInvite(api, name: fam!.name, familyId: fam!.id)
            pendingFamily = nil
            return true
        } catch { self.error = APIText.message(error); return false }
    }

    func lookup(_ raw: String) async -> Bool {
        guard !busy else { return false }
        busy = true; joining = true; error = nil; preview = nil
        if let api { defer { busy = false }; return await lookupLive(api, raw) }
        #if DEBUG
        try? await Task.sleep(for: latency)
        busy = false
        switch peek(raw) {
        case .success(let p): preview = p; return true
        case .failure(.expired): error = tr("this_code_expired_ask")
        case .failure(.notFound): error = tr("wrong_code_check_each")
        }
        return false
        #else
        busy = false
        return noServer()
        #endif
    }

    private func lookupLive(_ api: APIClient, _ raw: String) async -> Bool {
        do {
            let j = try await api.post("/invitations/preview", body: ["code": SetupRules.normalizeCode(raw)])
            guard let n = j?["family_name"] as? String else { throw APIError(status: 200, kind: .badResponse) }
            preview = .init(name: n, memberCount: j?["member_count"] as? Int ?? 0, adminName: j?["admin_name"] as? String ?? "")
            return true
        } catch { self.error = APIText.message(error, overrides: ["PAIRING_INVALID": tr("code_is_wrong_or")]); return false }
    }

    /// "Đồng ý tham gia": consumes the code (POST /invitations/redeem). Without a client it fails (DEBUG demo: true).
    func redeem(_ raw: String) async -> Bool {
        guard let api else {
            #if DEBUG
            return true
            #else
            return noServer()
            #endif
        }
        guard !busy else { return false }
        busy = true; error = nil
        defer { busy = false }
        do {
            let j = try await api.post("/invitations/redeem", body: ["code": SetupRules.normalizeCode(raw)])
            joinedRole = j?["role"] is String ? ServerRole.userRole(j?["role"] as? String) : .caregiver
            FamilyResolver.shared.reset()
            if let id = j?["id"] as? String { session?.familyId = id }
            return true
        } catch { self.error = APIText.message(error, overrides: ["PAIRING_INVALID": tr("code_expired_or_was")]); return false }
    }

    #if DEBUG
    func peek(_ raw: String) -> Result<FamilyPreview, JoinFailure> {
        let c = SetupRules.normalizeCode(raw)
        if c == "NGUYEN24" { return .success(.init(name: "Gia đình Nguyễn", memberCount: 5, adminName: "Mẹ Hà")) }   // i18n:demo
        if c == "HETHAN01" { return .failure(.expired) }
        if let m = created[c], !m.revoked {
            return m.expiresAt < now() ? .failure(.expired) : .success(.init(name: m.familyName, memberCount: 1, adminName: tr("you")))
        }
        return .failure(.notFound)
    }

    func renew() {
        guard var i = invite else { return }
        i.revoked = false; i.expiresAt = now().addingTimeInterval(48 * 3600)
        invite = i; created[i.code] = i
    }

    func revoke() {
        guard var i = invite else { return }
        i.revoked = true; invite = i; created[i.code] = i
    }
    #endif

    /// Live renew = revoke the old invitation, make a new one. Demo: same as `renew()`.
    func renewAsync() async {
        guard let api, let i = invite, let fid = i.familyId else {
            #if DEBUG
            return renew()
            #else
            return
            #endif
        }
        guard !busy else { return }
        busy = true; error = nil
        defer { busy = false }
        do {
            if let id = i.id { try await api.delete("/invitations/\(id)") }
            invite = try await newInvite(api, name: i.familyName, familyId: fid)
        } catch { self.error = APIText.message(error) }
    }

    /// Live revoke = DELETE /invitations/{id}; shown as revoked only after the server accepted.
    func revokeAsync() async {
        guard let api, var i = invite, let id = i.id else {
            #if DEBUG
            return revoke()
            #else
            return
            #endif
        }
        guard !busy else { return }
        busy = true; error = nil
        defer { busy = false }
        do { try await api.delete("/invitations/\(id)"); i.revoked = true; invite = i }
        catch { self.error = APIText.message(error) }
    }

    func isDead(_ i: FamilyInvite) -> Bool { i.revoked || i.expiresAt <= now() }

    /// Last step (C05): save the profile and enter the family. `hasFamily` last so the Gate switches once.
    func finish(name: String, style: UIStyle, session: AppSession) {
        session.displayName = name.trimmingCharacters(in: .whitespaces)
        session.style = style
        session.role = joining ? (joinedRole ?? .member) : .admin
        session.hasFamily = true
    }
}

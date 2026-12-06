import Foundation
import Observation

/// Pure validators (Vietnamese message or nil when valid). Mirrors `AuthRules` in the Flutter app.
enum AuthRules {
    static func name(_ v: String) -> String? {
        v.trimmingCharacters(in: .whitespaces).count < 2 ? tr("enter_your_name_at") : nil
    }
    static func identifier(_ v: String) -> String? {
        let t = v.trimmingCharacters(in: .whitespaces)
        let email = t.range(of: #"^[^\s@]+@[^\s@]+\.[^\s@]+$"#, options: .regularExpression) != nil
        let phone = t.range(of: #"^0\d{9}$"#, options: .regularExpression) != nil
        return email || phone ? nil : tr("enter_email_or_10")
    }
    static func password(_ v: String) -> String? { v.count < 8 ? tr("password_needs_at_least") : nil }
}

/// A demo device-pairing code (6 digits) an admin issued for one member.
struct PairCode: Equatable {
    let code: String, name: String, role: UserRole, expired: Bool
}

enum PairFailure: Error { case notFound, expired, used, server(String)
    var message: String {
        switch self {
        case .server(let m): L(m)
        case .expired: tr("code_expired_ask_manager")
        case .used: tr("this_code_was_already")
        case .notFound: tr("code_not_found_check")
        }
    }
}

/// In-memory demo accounts and actions (mirrors `InMemoryAuthRepository`). Real passwords are never stored client-side later.
@MainActor @Observable
final class AuthStore {
    struct Account { var name: String, password: String, hasFamily: Bool, role: UserRole }

    var busy = false
    var error: String?
    #if DEBUG
    // Demo accounts and pairing codes: DEBUG + `-fhDemo` and tests only. Empty until `seedDemo()`; Release has none.
    var latency: Duration = .milliseconds(500)
    private var accounts: [String: Account] = [:]
    private var pairCodes: [String: PairCode] = [:]
    private var usedCodes: Set<String> = []
    func seedDemo() {
        accounts = [
            "ha@familyhug.vn": .init(name: "Mẹ Hà", password: Demo.password, hasFamily: true, role: .admin),   // i18n:demo
            "cham@familyhug.vn": .init(name: "Cô Chăm", password: Demo.password, hasFamily: true, role: .caregiver),   // i18n:demo
            "giamho@familyhug.vn": .init(name: "Chú Giám", password: Demo.password, hasFamily: true, role: .guardian),   // i18n:demo
            "xem@familyhug.vn": .init(name: "Dì Xem", password: Demo.password, hasFamily: true, role: .viewer),   // i18n:demo
            "ba@familyhug.vn": .init(name: "Bà Lan", password: Demo.password, hasFamily: true, role: .member),   // i18n:demo
        ]
        pairCodes = [
            "123456": .init(code: "123456", name: "Bà Lan", role: .member, expired: false),   // i18n:demo
            "111111": .init(code: "111111", name: "Ông Hải", role: .member, expired: true),   // i18n:demo
        ]
    }
    #endif

    init() {}

    /// Live server mode: set by `attach`. nil keeps the in-memory demo behaviour.
    @ObservationIgnored private(set) var api: APIClient?
    func attach(api: APIClient, session: AppSession) { self.api = api }
    /// Views call this lazily; attaches only when the app runs against the server.
    func bind(_ env: AppEnvironment) { if env.live && api == nil { attach(api: env.api, session: env.session) } }
    /// No server client: nothing can be signed in or registered. Honest failure, never a fake success.
    private func noServer() -> Bool { error = tr("could_not_reach_server"); return false }

    func clearError() { error = nil }

    /// Sets the session from a server answer. `signedIn` last: the Gate reads all of them at once.
    private func enter(_ r: AuthResult, session: AppSession, api: APIClient) async {
        FamilyResolver.shared.reset()
        if r.hasFamily, let f = try? await FamilyResolver.shared.first(api) { session.familyId = f.id }
        session.userId = r.id
        session.role = r.role; session.displayName = r.name; session.hasFamily = r.hasFamily; session.signedIn = true
    }

    private func live(_ work: (APIClient) async throws -> AuthResult, session: AppSession, _ overrides: [String: String]) async -> Bool {
        guard let api else { return false }
        busy = true; error = nil
        defer { busy = false }
        do { await enter(try await work(api), session: session, api: api); return true }
        catch { self.error = APIText.message(error, overrides: overrides); return false }
    }

    /// Sign out: server session first (best effort), then tokens and session. Demo: session only.
    func logout(session: AppSession) async {
        if let api { await AuthAPI.logout(api) }
        FamilyResolver.shared.reset()
        session.signOut()
    }

    /// Refreshes the display name from /me (live only).
    func refreshMe(session: AppSession) async {
        guard let api, let me = try? await AuthAPI.me(api) else { return }
        session.displayName = me.name; session.userId = me.id
    }

    /// PATCH /me. The session name changes only after the server answered 200. Returns an error text, or nil when saved.
    func updateName(_ name: String, session: AppSession) async -> String? {
        guard let api else {
            #if DEBUG
            session.displayName = name.trimmingCharacters(in: .whitespaces); return nil   // demo mode only
            #else
            return tr("could_not_reach_server")
            #endif
        }
        guard !busy else { return nil }
        busy = true; defer { busy = false }
        do { session.displayName = try await AuthAPI.updateName(api, name: name); return nil }
        catch { return APIText.message(error) }
    }

    @discardableResult
    func login(_ id: String, _ password: String, session: AppSession) async -> Bool {
        guard !busy else { return false }
        if api != nil {
            let m = tr("wrong_account_or_password")
            return await live({ try await AuthAPI.login($0, id: id, password: password) }, session: session,
                              ["UNAUTHORIZED": m, "INVALID_CREDENTIALS": m])
        }
        #if DEBUG
        busy = true; error = nil
        try? await Task.sleep(for: latency)
        busy = false
        guard let a = accounts[id.trimmingCharacters(in: .whitespaces).lowercased()] else {
            error = tr("account_not_found_check"); return false
        }
        guard a.password == password else {
            error = tr("wrong_password_try_again"); return false
        }
        // signedIn last: the Gate reads all three at once.
        session.role = a.role; session.displayName = a.name; session.hasFamily = a.hasFamily; session.signedIn = true
        return true
        #else
        return noServer()
        #endif
    }

    @discardableResult
    func register(name: String, id: String, password: String, session: AppSession) async -> Bool {
        guard !busy else { return false }
        if api != nil { return await live({ try await AuthAPI.register($0, name: name, id: id, password: password) }, session: session, [:]) }
        #if DEBUG
        busy = true; error = nil
        try? await Task.sleep(for: latency)
        busy = false
        let key = id.trimmingCharacters(in: .whitespaces).lowercased()
        let n = name.trimmingCharacters(in: .whitespaces)
        guard accounts[key] == nil else { error = tr("this_account_already_exists"); return false }
        accounts[key] = .init(name: n, password: password, hasFamily: false, role: .member)
        session.role = .member; session.displayName = n; session.hasFamily = false; session.signedIn = true
        return true
        #else
        return noServer()
        #endif
    }

    /// Same answer whether or not the account exists: do not leak which accounts are registered.
    func reset(_ id: String) async -> Bool {
        guard !busy else { return false }
        if let api {
            busy = true; error = nil
            defer { busy = false }
            do { try await AuthAPI.forgot(api, id: id); return true }
            catch { self.error = (error as? APIError)?.kind == .notConfigured
                ? tr("password_recovery_is_not") : APIText.message(error); return false }
        }
        #if DEBUG
        busy = true; error = nil
        try? await Task.sleep(for: latency)
        busy = false
        return true
        #else
        return noServer()
        #endif
    }

    #if DEBUG
    func peekCode(_ code: String) -> Result<PairCode, PairFailure> {
        let c = code.trimmingCharacters(in: .whitespaces)
        if let p = pairCodes[c] { return p.expired ? .failure(.expired) : .success(p) }
        return .failure(usedCodes.contains(c) ? .used : .notFound)
    }

    /// Signs this device in as the code's person; the code is used up.
    func signIn(code: String, session: AppSession) -> PairFailure? {
        switch peekCode(code) {
        case .failure(let f): return f
        case .success(let p):
            let c = code.trimmingCharacters(in: .whitespaces)
            pairCodes[c] = nil; usedCodes.insert(c)
            session.role = p.role; session.displayName = p.name; session.hasFamily = true; session.signedIn = true
            return nil
        }
    }
    #endif

    // MARK: Device pairing against the server (a typed code is 8 characters; the demo uses 6 digits)

    private static func secret(_ raw: String) -> JSON {
        let t = raw.trimmingCharacters(in: .whitespaces)
        return t.count > 8 ? ["token": t] : ["code": t.uppercased()]
    }
    private static func pairFailure(_ e: Error) -> PairFailure {
        (e as? APIError)?.code == "PAIRING_INVALID" ? .notFound : .server(APIText.message(e))
    }

    /// Who an unused code is for, without using it up.
    func peekCodeLive(_ code: String) async -> Result<PairCode, PairFailure> {
        guard let api else {
            #if DEBUG
            return peekCode(code)
            #else
            return .failure(.server(tr("could_not_reach_server")))
            #endif
        }
        do {
            let j = try await api.post("/pairing/preview", body: Self.secret(code), auth: false)
            guard let m = j?["member"] as? JSON, let n = m["display_name"] as? String else { throw APIError(status: 200, kind: .badResponse) }
            return .success(.init(code: code, name: n, role: .member, expired: false))
        } catch { return .failure(Self.pairFailure(error)) }
    }

    /// Uses the code and keeps the device-bound member session. The member never gets adult permissions.
    func signInLive(code: String, session: AppSession) async -> PairFailure? {
        guard let api else {
            #if DEBUG
            return signIn(code: code, session: session)
            #else
            return .server(tr("could_not_reach_server"))
            #endif
        }
        guard !busy else { return nil }
        busy = true; defer { busy = false }
        var body = Self.secret(code)
        body["platform"] = "ios"; body["notice_version"] = "2026-12"
        do {
            let j = try await api.post("/pairing/redeem", body: body, auth: false)
            guard let a = j?["access_token"] as? String, let r = j?["refresh_token"] as? String, let m = j?["member"] as? JSON,
                  let n = m["display_name"] as? String else { throw APIError(status: 200, kind: .badResponse) }
            api.tokens.save(access: a, refresh: r)
            FamilyResolver.shared.reset()
            if let f = m["family_id"] as? String { session.familyId = f }
            if let id = m["id"] as? String { session.userId = id }
            session.role = .member; session.displayName = n; session.hasFamily = true; session.signedIn = true
            return nil
        } catch { return Self.pairFailure(error) }
    }
}

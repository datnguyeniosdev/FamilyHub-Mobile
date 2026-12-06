import Foundation
import Security

/// The server answered with `{"error":{"code","message","request_id"}}`.
/// Stable machine-readable error codes from the server (docs/api/Error_Catalog.md). Use these, never string literals.
enum APICode: String, CaseIterable {
    case unauthorized = "UNAUTHORIZED"
    case invalidCredentials = "INVALID_CREDENTIALS"
    case refreshTokenReused = "REFRESH_TOKEN_REUSED"
    case forbidden = "FORBIDDEN"
    case notFound = "NOT_FOUND"
    case pairingInvalid = "PAIRING_INVALID"
    case occurrenceExpired = "OCCURRENCE_EXPIRED"
    case occurrenceClosed = "OCCURRENCE_CLOSED"
    case occurrenceNotDue = "OCCURRENCE_NOT_DUE"
    case validationFailed = "VALIDATION_FAILED"
    case identifierTaken = "IDENTIFIER_TAKEN"
    case idempotencyKeyReused = "IDEMPOTENCY_KEY_REUSED"
    case planLimitReached = "PLAN_LIMIT_REACHED"
    case rateLimited = "RATE_LIMITED"
    case notConfigured = "NOT_CONFIGURED"
    case lastOrganizer = "LAST_ORGANIZER"
    case badResponse = "BAD_RESPONSE"
}

struct APIError: Error, Equatable {
    let status: Int
    let code: String
    var requestId: String? = nil
    /// `error.details` from the server, values as text (PLAN_LIMIT_REACHED: limit, max, used, plan).
    var details: [String: String] = [:]
    /// The known code, or nil for one this app does not know yet (it still has `code` for display and logs).
    var kind: APICode? { APICode(rawValue: code) }
    init(status: Int, code: String, requestId: String? = nil, details: [String: String] = [:]) {
        self.status = status; self.code = code; self.requestId = requestId; self.details = details
    }
    init(status: Int, kind: APICode, requestId: String? = nil) { self.init(status: status, code: kind.rawValue, requestId: requestId) }
}

/// Could not reach the server (offline, timeout, TLS). Safe to queue and retry for idempotent calls.
struct NetworkError: Error { var underlying: String = "" }

typealias JSON = [String: Any]

protocol TokenStore: AnyObject {
    var access: String? { get }
    var refresh: String? { get }
    func save(access: String, refresh: String)
    func clear()
}

/// Tokens in the Keychain (this device only, not backed up).
final class KeychainTokenStore: TokenStore {
    private let service: String
    init(service: String = "vn.familyhug.native.tokens") { self.service = service }
    var access: String? { read("access") }
    var refresh: String? { read("refresh") }
    func save(access: String, refresh: String) { write("access", access); write("refresh", refresh) }
    func clear() { delete("access"); delete("refresh") }

    private func query(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: key]
    }
    private func read(_ key: String) -> String? {
        var q = query(key); q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }
    private func write(_ key: String, _ value: String) {
        delete(key)
        var q = query(key)
        q[kSecValueData as String] = Data(value.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(q as CFDictionary, nil)
    }
    private func delete(_ key: String) { SecItemDelete(query(key) as CFDictionary) }
}

final class MemoryTokenStore: TokenStore {
    var access: String?
    var refresh: String?
    func save(access: String, refresh: String) { self.access = access; self.refresh = refresh }
    func clear() { access = nil; refresh = nil }
}

enum APIConfig {
    /// Server root (no /v1), or nil when none is configured. Source: Info.plist `FHApiBaseURL` (build setting
    /// `FH_API_BASE_URL`; Debug = http://127.0.0.1:8787, Release = empty until a production host is set).
    /// DEBUG only: `-fhApi http://host:port` and UserDefaults `fh.apiBase` override it. Release accepts https only.
    static var baseURL: URL? {
        #if DEBUG
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "-fhApi"), i + 1 < a.count, let u = URL(string: a[i + 1]) { return u }
        if let s = UserDefaults.standard.string(forKey: "fh.apiBase"), let u = URL(string: s) { return u }
        #endif
        let raw = (Bundle.main.object(forInfoDictionaryKey: "FHApiBaseURL") as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
        return validated(raw)
    }
    /// Pure rule (unit tested): a usable server root has a host and, outside DEBUG, https.
    static func validated(_ raw: String) -> URL? {
        guard let u = URL(string: raw), let scheme = u.scheme?.lowercased(), u.host?.isEmpty == false else { return nil }
        #if DEBUG
        return ["http", "https"].contains(scheme) ? u : nil
        #else
        return scheme == "https" ? u : nil
        #endif
    }
    static var configured: Bool { baseURL != nil }
    /// The app always talks to the server. In-memory demo data exists only in DEBUG builds, and only with `-fhDemo`.
    static var live: Bool {
        #if DEBUG
        return !ProcessInfo.processInfo.arguments.contains("-fhDemo")
        #else
        return true
        #endif
    }
}

/// Thin JSON client for the Family Hug server (OpenAPI 3.1 at /openapi.yaml, API under /v1).
/// On 401 it rotates the refresh token once (single flight) and retries. A rotated refresh token is never reused: the
/// server revokes the whole session if it is replayed. Mirrors the Flutter `ApiClient`.
actor APIClient {
    private let base: URL
    private let session: URLSession
    nonisolated let tokens: TokenStore
    private var refreshing: Task<Bool, Never>?
    /// Called when the session can no longer be refreshed. The app returns to sign-in.
    private var onSignedOut: (@Sendable () -> Void)?

    init(base: URL = APIConfig.baseURL ?? URL(string: "https://server-not-configured.invalid")!, tokens: TokenStore = KeychainTokenStore(), session: URLSession? = nil) {
        self.base = base
        self.tokens = tokens
        if let session { self.session = session } else {
            let c = URLSessionConfiguration.ephemeral
            c.timeoutIntervalForRequest = 15
            c.waitsForConnectivity = false
            self.session = URLSession(configuration: c)
        }
    }

    func setSignedOutHandler(_ f: @escaping @Sendable () -> Void) { onSignedOut = f }

    @discardableResult
    func get(_ path: String, auth: Bool = true) async throws -> JSON? { try await request("GET", path, auth: auth) }
    @discardableResult
    func post(_ path: String, body: JSON? = nil, headers: [String: String] = [:], auth: Bool = true) async throws -> JSON? {
        try await request("POST", path, body: body, headers: headers, auth: auth)
    }
    @discardableResult
    func patch(_ path: String, body: JSON, auth: Bool = true) async throws -> JSON? { try await request("PATCH", path, body: body, auth: auth) }
    @discardableResult
    func delete(_ path: String, auth: Bool = true) async throws -> JSON? { try await request("DELETE", path, auth: auth) }

    func request(_ method: String, _ path: String, body: JSON? = nil, headers: [String: String] = [:], auth: Bool = true) async throws -> JSON? {
        do { return try await once(method, path, body, headers, auth) }
        catch let e as APIError where auth && e.status == 401 && e.kind == .unauthorized && tokens.refresh != nil {
            if await refreshOnce() { return try await once(method, path, body, headers, auth) }
            throw e
        }
    }

    private func refreshOnce() async -> Bool {
        if let t = refreshing { return await t.value }
        let t = Task { await self.refresh() }
        refreshing = t
        let ok = await t.value
        refreshing = nil
        return ok
    }

    private func refresh() async -> Bool {
        guard let rt = tokens.refresh else { return false }
        do {
            let r = try await once("POST", "/auth/refresh", ["refresh_token": rt], [:], false)
            guard let a = r?["access_token"] as? String, let n = r?["refresh_token"] as? String else { return false }
            tokens.save(access: a, refresh: n)
            return true
        } catch is APIError {
            tokens.clear()   // revoked, reused or expired: sign in again
            onSignedOut?()
            return false
        } catch { return false }   // offline: keep the tokens
    }

    private func once(_ method: String, _ path: String, _ body: JSON?, _ headers: [String: String], _ auth: Bool) async throws -> JSON? {
        guard var comps = URLComponents(url: base, resolvingAgainstBaseURL: false) else { throw NetworkError(underlying: "bad base") }
        let u = URLComponents(string: path) ?? URLComponents()
        comps.path = (comps.path.hasSuffix("/") ? String(comps.path.dropLast()) : comps.path) + "/v1" + u.path
        comps.percentEncodedQuery = u.percentEncodedQuery
        guard let url = comps.url else { throw NetworkError(underlying: "bad url") }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if auth, let a = tokens.access { req.setValue("Bearer \(a)", forHTTPHeaderField: "Authorization") }
        headers.forEach { req.setValue($1, forHTTPHeaderField: $0) }
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let data: Data, res: URLResponse
        do { (data, res) = try await session.data(for: req) }
        catch { throw NetworkError(underlying: error.localizedDescription) }
        let status = (res as? HTTPURLResponse)?.statusCode ?? 0
        if (200..<300).contains(status) {
            if data.isEmpty { return nil }
            return (try? JSONSerialization.jsonObject(with: data)) as? JSON
        }
        let err = ((try? JSONSerialization.jsonObject(with: data)) as? JSON)?["error"] as? JSON
        let details = (err?["details"] as? JSON)?.mapValues { "\($0)" } ?? [:]
        throw APIError(status: status, code: err?["code"] as? String ?? "HTTP_\(status)", requestId: err?["request_id"] as? String, details: details)
    }
}

extension APIClient {
    /// Reads a list response that may be a bare array or `{ "items": [...] }`.
    nonisolated static func items(_ r: JSON?, key: String = "items") -> [JSON] { (r?[key] as? [JSON]) ?? [] }
}

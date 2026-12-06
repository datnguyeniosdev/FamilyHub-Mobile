import Foundation

/// Server error code -> copy in the app language (values are keys, translated with `L` at the moment of use) (mirrors `failureFor` + the Flutter screens). Unreachable server is said honestly.
enum APIText {
    // Computed, not stored: the text follows the language chosen now.
    static var offline: String { tr("error_cannot_reach_server_check") }
    static var notAvailable: String { tr("error_this_feature_is_not") }

    private static let table: [APICode: String] = [
        .unauthorized: "error_wrong_account_or_password",
        .invalidCredentials: "error_wrong_account_or_password",
        .refreshTokenReused: "your_session_has_expired",
        .forbidden: "error_you_do_not_have",
        .notFound: "error_this_data_was_not",
        .pairingInvalid: "error_code_is_wrong_expired",
        .occurrenceExpired: "error_expired",
        .occurrenceClosed: "error_expired",
        .validationFailed: "error_information_is_not_valid",
        .identifierTaken: "this_account_already_exists",
        .idempotencyKeyReused: "error_duplicate_request_try_again",
        .planLimitReached: "error_your_current_plans_limit",
        .rateLimited: "error_too_many_attempts_wait",
        .notConfigured: "error_this_feature_is_not",
        .lastOrganizer: "error_transfer_ownership_to_someone",
        .badResponse: "error_server_sent_data_that",
    ]

    /// `overrides` lets a screen word one code for its own context (e.g. login: UNAUTHORIZED).
    static func message(_ e: Error, overrides: [String: String] = [:]) -> String {
        if e is NetworkError { return offline }
        if let a = e as? APIError {
            if let o = overrides[a.code] { return L(o) }
            if let t = a.kind.flatMap({ table[$0] }) { return L(t) }
            return tr("error_server_error_value_try", a.code)
        }
        return tr("error_something_went_wrong_try")
    }
}

struct AuthResult: Equatable { let id: String, name: String, hasFamily: Bool, role: UserRole }

/// Auth endpoints (mirrors `HttpAuthRepository`). Tokens are saved on login/register.
enum AuthAPI {
    static func login(_ api: APIClient, id: String, password: String) async throws -> AuthResult {
        let r = try await api.post("/auth/login", body: ["identifier": id.trimmingCharacters(in: .whitespaces), "password": password], auth: false)
        return try store(api, r)
    }

    static func register(_ api: APIClient, name: String, id: String, password: String) async throws -> AuthResult {
        let r = try await api.post("/auth/register", body: ["identifier": id.trimmingCharacters(in: .whitespaces), "password": password,
                                                             "display_name": name.trimmingCharacters(in: .whitespaces)], auth: false)
        return try store(api, r)
    }

    /// The server has no email provider yet: NOT_CONFIGURED (501).
    static func forgot(_ api: APIClient, id: String) async throws {
        try await api.post("/auth/password/forgot", body: ["email": id.trimmingCharacters(in: .whitespaces)], auth: false)
    }

    /// Revokes the session server-side (best effort), then forgets the tokens whatever the answer.
    static func logout(_ api: APIClient) async {
        _ = try? await api.post("/auth/logout")
        api.tokens.clear()
    }

    static func me(_ api: APIClient) async throws -> (id: String, name: String)? {
        guard let j = try await api.get("/me"), let id = j["id"] as? String, let n = j["display_name"] as? String else { return nil }
        return (id, n)
    }

    /// PATCH /me: the account's display name. Returns the name the server stored (200), or throws.
    static func updateName(_ api: APIClient, name: String) async throws -> String {
        let j = try await api.patch("/me", body: ["display_name": name.trimmingCharacters(in: .whitespaces)])
        guard let n = j?["display_name"] as? String else { throw APIError(status: 200, kind: .badResponse) }
        return n
    }

    private static func store(_ api: APIClient, _ r: JSON?) throws -> AuthResult {
        guard let r else { throw APIError(status: 200, kind: .badResponse) }
        let t = (r["tokens"] as? JSON) ?? r   // flat today; the spec nests under "tokens"
        guard let a = t["access_token"] as? String, let n = t["refresh_token"] as? String,
              let u = r["user"] as? JSON, let name = u["display_name"] as? String else { throw APIError(status: 200, kind: .badResponse) }
        api.tokens.save(access: a, refresh: n)
        return AuthResult(id: u["id"] as? String ?? "me", name: name, hasFamily: u["has_family"] as? Bool ?? false, role: ServerRole.userRole(u["role"] as? String))
    }
}

import Foundation

/// Notification preferences, data export, account deletion and push-token registration (all adult-session calls).
struct SettingsAPI {
    let api: APIClient
    init(api: APIClient) { self.api = api }

    /// Server `success_notifications` = "Stay Connected" (also tell me when someone confirmed).
    func successNotifications() async throws -> Bool {
        let r = try await api.get("/notification-preferences")
        guard let v = r?["success_notifications"] as? Bool else { throw APIError(status: 200, kind: .badResponse) }
        return v
    }

    @discardableResult
    func setSuccessNotifications(_ on: Bool) async throws -> Bool {
        let r = try await api.patch("/notification-preferences", body: ["success_notifications": on])
        return r?["success_notifications"] as? Bool ?? on
    }

    /// The caller's own data as JSON text (right to export).
    func exportData() async throws -> String {
        let r = try await api.post("/me/data-export")
        let d = try JSONSerialization.data(withJSONObject: r ?? [:], options: [.prettyPrinted, .sortedKeys])
        return String(data: d, encoding: .utf8) ?? "{}"
    }

    /// Password re-auth. Anonymizes the account and revokes access (204).
    func deleteAccount(password: String) async throws { _ = try await api.request("DELETE", "/me", body: ["password": password]); api.tokens.clear() }

    /// Just the call; APNs wiring is elsewhere. Registered at most once per value by the caller.
    func registerPushToken(_ token: String, platform: String = "ios") async throws {
        try await api.post("/devices/push-token", body: ["token": token, "platform": platform])
    }
}

import Foundation

/// Server roles are organizer | caregiver | viewer. "Guardian" is not sent. A new account (role "") maps to admin
/// because it is about to create a family (same as Flutter).
enum ServerRole {
    static func userRole(_ s: String?) -> UserRole {
        switch s { case "caregiver": .caregiver; case "viewer": .viewer; default: .admin }
    }
    static func wire(_ r: UserRole) -> String? {
        switch r { case .admin: "organizer"; case .caregiver: "caregiver"; case .viewer: "viewer"; default: nil }
    }
}

enum ServerDate {
    static func parse(_ s: String?) -> Date? {
        guard let s else { return nil }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: s)
    }
}

/// The app's selected family starts as a demo slug ("nguyen"); against the server any non-UUID means "my first family"
/// (mirrors Flutter `FamilyResolver`). One cache for all stores; `reset()` on sign-in/out, create, join, leave.
@MainActor
final class FamilyResolver {
    static let shared = FamilyResolver()
    struct Entry: Equatable { let id: String, name: String }
    private var first: Entry?

    func reset() { first = nil }

    func families(_ api: APIClient) async throws -> [Entry] {
        let j = try await api.get("/families")
        return APIClient.items(j, key: "families").compactMap {
            guard let id = $0["id"] as? String, let n = $0["name"] as? String else { return nil }
            return Entry(id: id, name: n)
        }
    }

    func first(_ api: APIClient) async throws -> Entry {
        if let first { return first }
        guard let f = try await families(api).first else { throw APIError(status: 404, kind: .notFound) }
        first = f
        return f
    }

    func resolve(_ api: APIClient, _ id: String) async throws -> String {
        UUID(uuidString: id) != nil ? id : try await first(api).id
    }
}

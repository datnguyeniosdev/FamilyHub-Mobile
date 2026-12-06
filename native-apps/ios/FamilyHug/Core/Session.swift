import Foundation
import Observation

/// Permission. Decides what a user may do and which Home they land on. The server must repeat every check (hiding UI is not security).
enum UserRole: String, CaseIterable, Identifiable, Codable {
    case admin, caregiver, guardian, viewer, member
    var id: String { rawValue }
    /// Sees the family dashboard, everyone's history and overdue alerts.
    var seesFamily: Bool { self != .member }
    var canManageSchedules: Bool { self == .admin || self == .caregiver || self == .guardian }
    var canRemind: Bool { canManageSchedules }
    var canAddMembers: Bool { self == .admin || self == .guardian }
    var canChangeRoles: Bool { self == .admin }
    var canRemoveMembers: Bool { self == .admin }
    var title: String {
        switch self {
        case .admin: tr("owner")
        case .caregiver: tr("caregiver")
        case .guardian: tr("guardian")
        case .viewer: tr("viewer")
        case .member: tr("member")
        }
    }
    var hint: String {
        switch self {
        case .admin: tr("full_control_invite_permissions")
        case .caregiver: tr("see_everyone_call_remind")
        case .guardian: tr("like_caregiver_plus_adds")
        case .viewer: tr("view_shared_status_only")
        case .member: tr("your_own_check_ins")
        }
    }
}

/// One app, many users: `role` sets permissions, `style` only changes the look.
@MainActor @Observable
final class AppSession {
    var signedIn: Bool { didSet { save() } }
    var hasFamily: Bool { didSet { save() } }
    var role: UserRole { didSet { save() } }
    var style: UIStyle { didSet { save() } }
    var userId: String
    var displayName: String { didSet { save() } }
    /// Family the dashboard is showing (family switch, D04).
    var familyId: String { didSet { save() } }

    private let defaults: UserDefaults
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        signedIn = defaults.bool(forKey: "fh.signedIn")
        hasFamily = defaults.object(forKey: "fh.hasFamily") as? Bool ?? false
        role = UserRole(rawValue: defaults.string(forKey: "fh.role") ?? "") ?? .member
        style = UIStyle(rawValue: defaults.string(forKey: "fh.style") ?? "") ?? .standard
        userId = "me"
        // Neutral until the server says who this is (login: /me and /families).
        displayName = defaults.string(forKey: "fh.name") ?? ""
        familyId = defaults.string(forKey: "fh.family") ?? ""
        #if DEBUG
        // Preview switches (no sign-in): `-fhRole member -fhStyle senior`.
        let a = ProcessInfo.processInfo.arguments
        if a.contains("-fhDemo") {   // demo data uses the demo family, not one saved from a live login
            familyId = "nguyen"
            if defaults.object(forKey: "fh.hasFamily") == nil { hasFamily = true }
            if defaults.string(forKey: "fh.role") == nil { role = .admin }
            if defaults.string(forKey: "fh.name") == nil { displayName = "Mẹ Hà" }   // i18n:demo
        }
        if let i = a.firstIndex(of: "-fhRole"), i + 1 < a.count, let r = UserRole(rawValue: a[i + 1]) { role = r; signedIn = true; hasFamily = true }
        if let i = a.firstIndex(of: "-fhStyle"), i + 1 < a.count, let s = UIStyle(rawValue: a[i + 1]) { style = s; signedIn = true; hasFamily = true }
        if a.contains("-fhNoFamily") { signedIn = true; hasFamily = false }
        // UI tests: start from a clean install (no session, no tokens).
        if a.contains("-fhFreshSession") { KeychainTokenStore().clear(); signedIn = false; hasFamily = false; role = .member; style = .standard }
        #endif
    }

    func signOut() { signedIn = false; hasFamily = false; role = .member }

    private func save() {
        defaults.set(signedIn, forKey: "fh.signedIn")
        defaults.set(hasFamily, forKey: "fh.hasFamily")
        defaults.set(role.rawValue, forKey: "fh.role")
        defaults.set(style.rawValue, forKey: "fh.style")
        defaults.set(displayName, forKey: "fh.name")
        defaults.set(familyId, forKey: "fh.family")
    }
}

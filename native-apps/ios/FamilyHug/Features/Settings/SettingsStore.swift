import Foundation
import Observation
import SwiftUI

// MARK: Domain (mirrors settings/domain/settings.dart and members.dart NotificationPrefs / NotificationPolicy)

struct EmergencyContact: Codable, Hashable { var name: String; var phone: String }

/// What a person wants to be told about. SOS can never be switched off: it is the safety net.
struct NotificationPrefs: Codable, Equatable {
    var reminders = true
    var overdueAlerts = true
    var sound = true
    var quietHours = false
    /// false = Peace of Mind (exceptions and SOS only); true = Stay Connected (also "X confirmed").
    var confirmations = false
    var sosAlerts: Bool { true }
}

enum NotificationKind { case reminder, overdue, confirmed, sos }

/// The single place that decides whether a notification may reach a person right now. Quiet hours 22:00-06:00; SOS always passes.
enum NotificationPolicy {
    static func inQuietHours(_ now: Date, calendar: Calendar = .current) -> Bool {
        let h = calendar.component(.hour, from: now); return h >= 22 || h < 6
    }
    static func shouldNotify(_ kind: NotificationKind, _ p: NotificationPrefs, at now: Date, calendar: Calendar = .current) -> Bool {
        let quiet = p.quietHours && inQuietHours(now, calendar: calendar)
        switch kind {
        case .sos: return true
        case .reminder: return p.reminders && !quiet
        case .confirmed: return p.confirmations && !quiet
        case .overdue: return p.overdueAlerts && !quiet
        }
    }
}

enum Appearance: String, CaseIterable, Identifiable { case system, light, dark
    var id: String { rawValue }
    var title: String { switch self { case .system: tr("system"); case .light: tr("settings_light"); case .dark: tr("dark") } }
    var scheme: ColorScheme? { switch self { case .system: nil; case .light: .light; case .dark: .dark } }
}

enum ContactRules {
    static let max = 5
    static func name(_ v: String) -> String? { v.trimmingCharacters(in: .whitespaces).count < 2 ? tr("enter_name_at_least") : nil }
    static func phone(_ v: String) -> String? {
        let t = v.trimmingCharacters(in: .whitespaces)
        return t.count == 10 && t.first == "0" && t.allSatisfy(\.isASCII) && t.allSatisfy(\.isNumber) ? nil : tr("phone_number_has_10")
    }
    /// A person may be demoted or removed only if the family keeps another admin.
    static func canLoseAdmin(roles: [String: UserRole], target: String) -> Bool {
        roles[target] != .admin || roles.values.filter { $0 == .admin }.count > 1
    }
}

// MARK: Store

@MainActor @Observable
final class SettingsStore {
    static let textScales: [(label: String, size: DynamicTypeSize)] =
        [(tr("default"), .large), (tr("large"), .xLarge), (tr("extra_large"), .xxLarge), (tr("largest"), .xxxLarge)]

    var phone: String { didSet { save() } }
    /// Index into `textScales`.
    var textScaleIndex: Int { didSet { save() } }
    var haptics: Bool { didSet { save() } }
    var reduceMotion: Bool { didSet { save() } }
    var appearance: Appearance { didSet { save() } }
    var hideLockScreenContent: Bool { didSet { save() } }
    var shareReadReceipts: Bool { didSet { save() } }
    var prefs: NotificationPrefs { didSet { save() } }
    /// The person's own numbers (typed in Settings > Contacts, kept on this phone: the server has no phone field for them).
    /// Starts EMPTY. The first one is the primary: member Home "Call" dials it; none = the "add a number" state.
    private(set) var contacts: [EmergencyContact] { didSet { save() } }
    #if DEBUG
    /// Demo roles (DEBUG only). Live roles come from `MembersStore`.
    private(set) var roles: [String: UserRole] = ["me": .admin, "ong": .admin, "ba": .member, "kid": .member, "teen": .member]
    #endif
    /// Nearby-helper features need the server (Flutter: apiEnabled). Off in the offline demo; `-fhServer` turns it on for screenshots.
    var serverConnected = false

    // Nearby helpers (server-backed; the in-memory variants below are DEBUG demo only)
    var escalate = false
    var escalateSeconds = 180
    var escalateAddress = ""
    var consented: Set<String> = []
    var helpers: [(id: Int, name: String, accepted: Bool)] = []
    var freshCode: (name: String, code: String)?
    var isHelper = false
    #if DEBUG
    private var issuedCodes: Set<String> = []
    #endif

    // Live (server) state. Nil api = in-memory demo behaviour above.
    private var settingsAPI: SettingsAPI?
    private var sosAPI: SOSAPI?
    private(set) var liveHelpers: [APISosContact] = []
    /// Last honest error text from a server call (nil when the last call worked).
    var lastError: String?
    var isLive: Bool { settingsAPI != nil }

    private let defaults: UserDefaults
    private var loading = true
    var primary: EmergencyContact? { contacts.first }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        phone = defaults.string(forKey: "fh.phone") ?? ""
        textScaleIndex = min(max(defaults.integer(forKey: "fh.textScale"), 0), Self.textScales.count - 1)
        haptics = defaults.object(forKey: "fh.haptics") as? Bool ?? true
        reduceMotion = defaults.bool(forKey: "fh.reduceMotion")
        appearance = Appearance(rawValue: defaults.string(forKey: "fh.appearance") ?? "") ?? .system
        hideLockScreenContent = defaults.object(forKey: "fh.hideLock") as? Bool ?? true
        shareReadReceipts = defaults.object(forKey: "fh.receipts") as? Bool ?? true
        prefs = (defaults.data(forKey: "fh.prefs").flatMap { try? JSONDecoder().decode(NotificationPrefs.self, from: $0) }) ?? .init()
        contacts = (defaults.data(forKey: "fh.contacts").flatMap { try? JSONDecoder().decode([EmergencyContact].self, from: $0) }) ?? []
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-fhServer") { serverConnected = true }
        #endif
        loading = false
    }

    private func save() {
        guard !loading else { return }
        defaults.set(phone, forKey: "fh.phone"); defaults.set(textScaleIndex, forKey: "fh.textScale")
        defaults.set(haptics, forKey: "fh.haptics"); defaults.set(reduceMotion, forKey: "fh.reduceMotion")
        defaults.set(appearance.rawValue, forKey: "fh.appearance"); defaults.set(hideLockScreenContent, forKey: "fh.hideLock")
        defaults.set(shareReadReceipts, forKey: "fh.receipts")
        defaults.set(try? JSONEncoder().encode(prefs), forKey: "fh.prefs")
        defaults.set(try? JSONEncoder().encode(contacts), forKey: "fh.contacts")
    }

    // MARK: Contacts. Returns an error text or nil.

    func addContact(_ c: EmergencyContact) -> String? {
        if contacts.count >= Self.maxContacts { return tr("at_most_value_emergency", Self.maxContacts) }
        if contacts.contains(where: { $0.phone == c.phone }) { return tr("this_number_is_already") }
        contacts.append(c); return nil
    }
    static let maxContacts = ContactRules.max
    func removeContact(_ c: EmergencyContact) { contacts.removeAll { $0.phone == c.phone } }
    func insertContact(_ c: EmergencyContact, at i: Int) { contacts.insert(c, at: min(max(i, 0), contacts.count)) }
    /// One tap: this contact becomes the primary one that Home buttons dial.
    func makePrimary(_ c: EmergencyContact) { contacts = [c] + contacts.filter { $0.phone != c.phone } }

    #if DEBUG
    // MARK: Family ownership (demo)

    func role(of id: String) -> UserRole { roles[id] ?? .member }
    /// New admin first so the family is never without one.
    func transferOwner(from me: String, to id: String) { roles[id] = .admin; roles[me] = .member }
    func canLeave(_ me: String) -> Bool { ContactRules.canLoseAdmin(roles: roles, target: me) }

    // MARK: Nearby helpers (demo)

    func addHelper(_ name: String) {
        let code = String((0..<8).map { _ in "ABCDEFGHJKLMNPQRSTUVWXYZ23456789".randomElement()! })
        helpers.append((helpers.count + 1, name.trimmingCharacters(in: .whitespaces), false)); freshCode = (name, code); issuedCodes.insert(code)
    }
    /// One-time code a family gave a helper. Without a server only codes issued here are valid.
    func acceptHelperCode(_ code: String) -> Bool {
        let c = code.uppercased().trimmingCharacters(in: .whitespaces)
        guard issuedCodes.remove(c) != nil else { return false }
        isHelper = true
        if let i = helpers.firstIndex(where: { !$0.accepted }) { helpers[i].accepted = true }
        return true
    }
    func revokeHelper(_ id: Int) { helpers.removeAll { $0.id == id } }
    #endif

    /// Only the caller's own data: profile, contacts, own history (right to export).
    func exportJSON(name: String, ownEvents: [ActivityEvent]) -> String {
        let iso = ISO8601DateFormatter()
        let obj: [String: Any] = [
            "profile": ["name": name, "phone": phone],
            "emergencyContacts": contacts.map { ["name": $0.name, "phone": $0.phone] },
            "history": ownEvents.map { e -> [String: String] in
                var d = ["kind": e.kind.rawValue, "at": iso.string(from: e.at)]; if let n = e.note { d["note"] = n }; return d },
        ]
        let data = try? JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys])
        return data.flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }

    // MARK: Live (server) actions. Each returns an error text or nil; local state changes only after the server accepted.

    /// Called lazily by views with `env.live ? env.api : nil`. Safe to call repeatedly.
    func attach(api: APIClient?) {
        guard let api, settingsAPI == nil else { return }
        settingsAPI = SettingsAPI(api: api); sosAPI = SOSAPI(api: api); serverConnected = true
    }

    static func message(_ error: Error) -> String {
        if error is NetworkError { return tr("could_not_reach_server") }
        guard let e = error as? APIError else { return tr("something_went_wrong_please") }
        switch e.kind {
        case .unauthorized: return tr("your_session_has_expired")
        case .forbidden: return tr("you_do_not_have_permission")
        case .notFound: return tr("data_not_found")
        case .invalidCredentials: return tr("wrong_password")
        case .planLimitReached: return tr("your_plan_has_reached")
        case .rateLimited: return tr("too_fast_try_again")
        case .validationFailed: return tr("information_is_not_valid")
        default: return tr("server_could_not_handle", e.code)
        }
    }

    /// No server client: the write cannot happen. Honest text, never a fake success.
    private func noServer() -> String { let m = Self.message(NetworkError()); lastError = m; return m }

    private func run(_ body: () async throws -> Void) async -> String? {
        do { try await body(); lastError = nil; return nil }
        catch { let m = Self.message(error); lastError = m; return m }
    }

    @discardableResult
    func loadPrefs() async -> String? {
        guard let settingsAPI else { return nil }
        return await run { prefs.confirmations = try await settingsAPI.successNotifications() }
    }

    /// Stay Connected on/off. The choice is applied only after the server accepted it.
    func setConfirmations(_ on: Bool) async -> String? {
        guard let settingsAPI else {
            #if DEBUG
            prefs.confirmations = on; return nil
            #else
            return noServer()
            #endif
        }
        return await run { prefs.confirmations = try await settingsAPI.setSuccessNotifications(on) }
    }

    @discardableResult
    func loadSos() async -> String? {
        guard let sosAPI else { return nil }
        return await run {
            let p = try await sosAPI.policy()
            escalate = p.escalateToNearby; escalateSeconds = p.intervalSeconds; escalateAddress = p.locationLabel ?? ""
            consented = Set(p.consentedMemberIds)
            liveHelpers = try await sosAPI.contacts()
        }
    }

    func savePolicy() async -> String? {
        guard let sosAPI else { return noServer() }
        let label = escalateAddress.trimmingCharacters(in: .whitespaces)
        return await run {
            let p = try await sosAPI.setPolicy(APISosPolicy(intervalSeconds: escalateSeconds, escalateToNearby: escalate, locationLabel: label.isEmpty ? nil : label))
            escalate = p.escalateToNearby; escalateSeconds = p.intervalSeconds; escalateAddress = p.locationLabel ?? ""
            consented = Set(p.consentedMemberIds)
        }
    }

    func setConsent(memberId: String, agreed: Bool) async -> String? {
        guard let sosAPI else {
            #if DEBUG
            if agreed { consented.insert(memberId) } else { consented.remove(memberId) }; return nil
            #else
            return noServer()
            #endif
        }
        return await run {
            try await sosAPI.setConsent(memberId: memberId, agreed: agreed)
            if agreed { consented.insert(memberId) } else { consented.remove(memberId) }
        }
    }

    func addHelperLive(_ name: String) async -> String? {
        guard let sosAPI else {
            #if DEBUG
            addHelper(name); return nil
            #else
            return noServer()
            #endif
        }
        return await run {
            let c = try await sosAPI.addContact(name: name)
            liveHelpers.append(c)
            if let code = c.code { freshCode = (c.name, code) }
        }
    }

    func revokeHelperLive(_ id: String) async -> String? {
        guard let sosAPI else { return noServer() }
        return await run { try await sosAPI.revokeContact(id); liveHelpers.removeAll { $0.id == id } }
    }

    func acceptHelperCodeLive(_ code: String) async -> String? {
        let bad = tr("code_cannot_be_used")
        guard let sosAPI else {
            #if DEBUG
            return acceptHelperCode(code) ? nil : bad
            #else
            return noServer()
            #endif
        }
        do { try await sosAPI.acceptRole(code: code); isHelper = true; lastError = nil; return nil }
        catch let e as APIError where [400, 404, 409, 410].contains(e.status) { lastError = bad; return bad }
        catch { lastError = Self.message(error); return lastError }
    }

    /// Server export (right to export). Returns the JSON text, or an error text.
    func exportLive() async -> Result<String, Error> {
        guard let settingsAPI else { return .failure(NetworkError()) }
        do { return .success(try await settingsAPI.exportData()) } catch { lastError = Self.message(error); return .failure(error) }
    }

    func deleteAccountLive(password: String) async -> String? {
        guard let settingsAPI else { return noServer() }
        return await run { try await settingsAPI.deleteAccount(password: password) }
    }

    func registerPushToken(_ token: String) async -> String? {
        guard let settingsAPI else { return noServer() }
        return await run { try await settingsAPI.registerPushToken(token) }
    }

    func reset() {
        phone = ""; textScaleIndex = 0; haptics = true; reduceMotion = false; appearance = .system
        hideLockScreenContent = true; shareReadReceipts = true; prefs = .init(); contacts = []
    }
}

// MARK: Applying settings app-wide

/// Text size, reduced motion and appearance. Apply once at the root (`.fhSettings(env.settings)`); screens in this
/// feature apply it themselves through `FHPage` so they work even before the root does.
private struct SettingsModifier: ViewModifier {
    let s: SettingsStore
    func body(content: Content) -> some View {
        content
            .transformEnvironment(\.dynamicTypeSize) { if s.textScaleIndex > 0 { $0 = SettingsStore.textScales[s.textScaleIndex].size } }
            .preferredColorScheme(s.appearance.scheme)
            .transaction { if s.reduceMotion { $0.animation = nil } }
    }
}
extension View { func fhSettings(_ s: SettingsStore) -> some View { modifier(SettingsModifier(s: s)) } }

/// `Page` that follows the user's accessibility settings.
struct FHPage<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    @Environment(AppEnvironment.self) private var env
    var body: some View { Page(title: title) { content }.fhSettings(env.settings) }
}

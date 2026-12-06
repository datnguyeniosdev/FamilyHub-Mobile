import Foundation
import Observation
import StoreKit

enum Plan: String { case free, familyPlus = "family_plus"
    var title: String { self == .free ? tr("free") : "Family Plus" }
}

/// What the account's plan allows, exactly as GET /subscriptions/entitlements says (no client constants).
/// nil = the server did not report it; 0 = unlimited (the server uses 0 for "no limit", e.g. `history_days`).
struct PlanLimits: Equatable {
    var members: Int?
    var families: Int?
    var historyDays: Int?

    init(members: Int? = nil, families: Int? = nil, historyDays: Int? = nil) {
        self.members = members; self.families = families; self.historyDays = historyDays
    }
    init(json j: JSON) {
        members = j["max_members"] as? Int; families = j["max_families"] as? Int; historyDays = j["history_days"] as? Int
    }
    /// A number, or "Unlimited" for 0, or "-" when the server did not say.
    static func text(_ v: Int?) -> String { v.map { $0 == 0 ? tr("plan_unlimited") : "\($0)" } ?? "-" }
    static func daysText(_ v: Int?) -> String { v.map { $0 == 0 ? tr("plan_unlimited") : tr("value_days", $0) } ?? "-" }
}

/// Words for a PLAN_LIMIT_REACHED answer (`error.details`: limit, max, used, plan).
enum PlanLimitText {
    static func text(_ d: [String: String]) -> String {
        let plan = d["plan"].flatMap(Plan.init(rawValue:))?.title ?? d["plan"]
        if let plan, let max = d["max"].flatMap(Int.init) {
            if let used = d["used"].flatMap(Int.init) { return tr("value_plan_allows_up_to", plan, max, used) }
            return tr("value_plan_allows_up", plan, max)
        }
        return tr("your_plan_has_reached")
    }
}

/// Product ids to be created in App Store Connect. Until they exist, the paywall says so instead of faking a purchase.
enum StoreProducts {
    static let monthly = "vn.familyhug.native.plus.monthly"
    static let yearly = "vn.familyhug.native.plus.yearly"
    static let all = [monthly, yearly]
}

/// The account's plan. A plan changes only when the SERVER says so (entitlements) after a store purchase was verified.
/// Never shown as upgraded because a purchase sheet closed.
@MainActor @Observable
final class SubscriptionStore {
    /// nil until the server answered: "loading plan", never a guessed Free.
    private(set) var plan: Plan?
    private(set) var status = ""
    private(set) var expiresAt: Date?
    private(set) var limits: PlanLimits?
    private(set) var products: [Product] = []
    private(set) var busy = false
    /// Last result of a store action, shown in place on the screen.
    private(set) var message: String?
    private var api: APIClient?
    private var live = false

    func attach(api: APIClient, live: Bool) { self.api = api; self.live = live }

    var loaded: Bool { plan != nil }
    /// Plan name for text: "Loading plan..." until the server answered.
    var planTitle: String { plan?.title ?? tr("loading_plan") }

    /// Friendly pre-check ONLY when the server reported a member limit (`max_members`); otherwise the server decides
    /// (PLAN_LIMIT_REACHED). `currentCount` = members you already added (not counting yourself). 0 = unlimited.
    func canAddMember(currentCount: Int) -> Bool {
        guard let m = limits?.members, m > 0 else { return true }
        return currentCount < m
    }

    func apply(_ j: JSON) {
        plan = Plan(rawValue: j["plan"] as? String ?? "") ?? .free
        status = j["status"] as? String ?? ""
        expiresAt = (j["expires_at"] as? String).flatMap { ISO8601DateFormatter().date(from: $0) }
        limits = PlanLimits(json: j)
    }

    /// Back to "loading plan" (sign-out): the next account must not see this one's limits.
    func clear() { plan = nil; limits = nil; status = ""; expiresAt = nil; message = nil }

    /// Server entitlements. Without a server the plan stays unknown.
    func refresh() async {
        guard live, let api, !busy else { return }
        busy = true; defer { busy = false }
        do { if let j = try await api.get("/subscriptions/entitlements") { apply(j) } }
        catch { message = L(APIText.message(error)) }
    }

    func loadProducts() async {
        do { products = try await Product.products(for: StoreProducts.all).sorted { $0.price < $1.price } }
        catch { products = [] }
    }

    /// Buy. The plan changes only after the server verified the transaction.
    func purchase(_ p: Product) async {
        guard !busy else { return }
        busy = true; message = nil; defer { busy = false }
        do {
            switch try await p.purchase() {
            case .success(let v):
                guard case .verified(let t) = v else { message = tr("purchase_could_not_be"); return }
                if await verifyOnServer(jws: v.jwsRepresentation) { await t.finish() }
            case .pending: message = tr("purchase_is_waiting_for")
            case .userCancelled: break
            @unknown default: break
            }
        } catch { message = tr("could_not_buy_right") }
    }

    /// Restore purchases: ask the store for what this Apple ID owns, then let the server decide.
    func restore() async {
        guard !busy else { return }
        busy = true; message = nil; defer { busy = false }
        do { try await AppStore.sync() } catch { message = tr("could_not_reach_app"); return }
        var found = 0
        for await r in Transaction.currentEntitlements {
            if case .verified = r, await verifyOnServer(jws: r.jwsRepresentation) { found += 1 }
        }
        if found == 0, message == nil { message = tr("no_plan_to_restore") }
    }

    // MARK: Spoken text (VoiceOver)

    static func dateText(_ d: Date) -> String { d.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(FHTime.locale)) }
    /// Current plan and limits as one spoken sentence.
    var spokenSummary: String {
        guard let limits else { return tr("loading_plan") }
        var t = tr("current_plan_limits_value", planTitle, PlanLimits.text(limits.members), PlanLimits.text(limits.families), PlanLimits.daysText(limits.historyDays))
        if let e = expiresAt { t += " " + tr("expires_value", Self.dateText(e)) }
        return t
    }
    static func spokenProduct(name: String, price: String) -> String { tr("%@, %@", name, price) }

    private func verifyOnServer(jws: String) async -> Bool {
        guard live, let api else { message = tr("sign_in_with_real"); return false }
        do {
            let j = try await api.post("/subscriptions/verify", body: ["platform": "apple", "receipt": jws])
            if let j { apply(j) }
            await refresh()
            message = (plan ?? .free) == .free ? tr("server_has_not_activated") : tr("value_activated", planTitle)
            return (plan ?? .free) != .free
        } catch {
            message = L(APIText.message(error))   // NOT_CONFIGURED says "not available"
            return false
        }
    }
}

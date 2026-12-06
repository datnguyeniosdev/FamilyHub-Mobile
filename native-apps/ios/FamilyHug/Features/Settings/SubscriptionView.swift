import SwiftUI
import StoreKit

/// Plans, the current plan, Restore purchases. The plan shown is what the server reports; a closed purchase sheet changes nothing.
struct SubscriptionView: View {
    @Environment(AppEnvironment.self) private var env

    var body: some View {
        let s = env.subscription
        Page(title: tr("plan")) {
            Card(tint: Brand.sage) {
                VStack(alignment: .leading, spacing: 6) {
                    // Account detail: whose plan this is (the plan itself and the limits come from the server entitlements).
                    Text(env.session.displayName).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.inkSecondary)
                    Text("current_plan").font(.caption).foregroundStyle(Brand.inkSecondary)
                    Text(s.planTitle).font(.title.weight(.bold)).foregroundStyle(Brand.ink)
                    if let e = s.expiresAt { Text(tr("expires_value", SubscriptionStore.dateText(e))).font(.subheadline).foregroundStyle(Brand.inkSecondary) }
                }
            }
            // Plan and limits are one sentence for VoiceOver; the rows below stay for sighted reading.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(s.spokenSummary)
            SectionTitle(tr("limits"))
            if s.loaded {
                limitRow(tr("members_you_add"), PlanLimits.text(s.limits?.members), symbol: "person.2")
                limitRow(tr("family"), PlanLimits.text(s.limits?.families), symbol: "house")
                limitRow(tr("history_kept"), PlanLimits.daysText(s.limits?.historyDays), symbol: "clock")
            } else {
                Text("loading_plan").font(.body).foregroundStyle(Brand.inkSecondary)
            }
            if s.plan == .free {
                SectionTitle(tr("upgrade_to_family_plus"))
                Text("more_members_more_families").font(.body).foregroundStyle(Brand.inkSecondary)
                if s.products.isEmpty {
                    EmptyState(title: tr("no_plans_to_buy"), message: tr("plans_will_show_here"), symbol: "bag")
                }
                ForEach(s.products, id: \.id) { p in
                    SettingRow(title: p.displayName, subtitle: "\(p.displayPrice) · \(p.description)", symbol: "star.circle") { Task { await s.purchase(p) } }
                        .disabled(s.busy)
                        .a11yRow(SubscriptionStore.spokenProduct(name: p.displayName, price: p.displayPrice), value: p.description, hint: tr("a11y_buys_this_plan_you"), button: true)
                }
            }
            if let m = s.message {
                Text(L(m)).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.ink)
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Brand.warning.opacity(0.25), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityAddTraits(.updatesFrequently)
            }
            Button { Task { await s.restore() } } label: {
                if s.busy { ProgressView() } else { Text("restore_purchases") }
            }
            .buttonStyle(SecondaryButtonStyle()).disabled(s.busy).padding(.top, 8)
            .accessibilityLabel(tr("restore_purchases")).accessibilityValue(s.busy ? tr("a11y_working") : "")
            .accessibilityHint(tr("a11y_looks_for_plans_bought"))
            Link("manage_subscription_on_app", destination: URL(string: "https://apps.apple.com/account/subscriptions")!)
                .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 48)
            Text("paid_through_your_apple")
                .font(.caption).foregroundStyle(Brand.inkSecondary)
        }
        .task { await s.refresh(); await s.loadProducts() }
        // The result text is a live region: spoken when it appears, not only drawn.
        .onChange(of: s.message) { _, m in if let m { A11y.announce(m) } }
    }

    private func limitRow(_ title: String, _ value: String, symbol: String) -> some View {
        SettingRow(title: title, symbol: symbol) { Text(value).font(.body.weight(.bold)).foregroundStyle(Brand.primary) }
            .accessibilityElement(children: .combine)
    }
}

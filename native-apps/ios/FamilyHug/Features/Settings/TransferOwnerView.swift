import SwiftUI

/// Hand the family to someone else. The new admin is set first so the family is never without one.
struct TransferOwnerView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var target: MemberRecord?
    @State private var done: String?
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        let s = env.session
        // Real adults of the family (members.all, from the server). Profiles without an account cannot become owner.
        let others = env.members.all.filter { $0.id != s.userId && !env.members.isManaged($0.id) }
        FHPage(title: tr("transfer_admin")) {
            if let done {
                Card(tint: Brand.sage) { Label(tr("handed_over_to_value", done), systemImage: "checkmark.circle").foregroundStyle(Brand.ink) }
            } else {
                Text("choose_who_becomes_admin").foregroundStyle(Brand.ink)
                if others.isEmpty { EmptyState(title: tr("no_one_to_transfer"), message: tr("invite_your_family_first"), symbol: "person.2") }
                ForEach(others) { m in
                    SettingRow(title: m.name, subtitle: m.role.title, avatarName: m.name) { target = m }
                        .a11yRow(tr("a11y_hand_over_to_value", m.name), value: m.role.title, hint: tr("a11y_asks_again_before_handing"), button: true)
                }
                if let error { Text(L(error)).font(.subheadline).foregroundStyle(Brand.emergency).accessibilityAddTraits(.updatesFrequently) }
            }
        }
        .task { if env.members.all.isEmpty { await env.members.refresh() } }
        .confirmationDialog(tr("transfer_admin_to_value", target?.name ?? ""), isPresented: Binding(get: { target != nil }, set: { if !$0 { target = nil } }), titleVisibility: .visible) {
            Button("transfer") {
                if let t = target, !busy {
                    busy = true; error = nil
                    Task {
                        // Server first (POST /families/{fid}/transfer): "handed over" only after it accepted; the store sets our role.
                        #if DEBUG
                        if !env.live { env.settings.transferOwner(from: s.userId, to: t.id); s.role = .member; done = t.name; busy = false; return }
                        #endif
                        if let e = await env.members.transferOwnership(to: t.id) { error = e; A11y.announce(e) }
                        else { done = t.name; A11y.announce(tr("handed_over_to_value", t.name)) }
                        busy = false
                    }
                }
                target = nil
            }
            Button("cancel", role: .cancel) { target = nil }
        } message: { Text("you_will_no_longer_manage") }
    }
}

import SwiftUI

/// G04 Permissions for one member. One tap changes the role; only an admin may; the last admin cannot be demoted.
struct MemberRoleView: View {
    let id: String
    @Environment(AppEnvironment.self) private var env
    @State private var problem: String?
    @State private var pendingSelf: UserRole?

    var body: some View {
        let m = env.members.member(id)
        let allowed = env.session.role.canChangeRoles
        Page(title: tr("permissions")) {
            if let m {
                Text(tr("value_s_role", m.name)).font(.title2.weight(.bold)).foregroundStyle(Brand.ink)
                ForEach(UserRole.allCases) { r in
                    MemberChoiceCard(title: r.title, subtitle: r.hint, symbol: "shield", selected: m.role == r, enabled: allowed) {
                        if id == env.session.userId && r != .admin && m.role == .admin { pendingSelf = r } else { apply(r) }
                    }
                }
                if let problem { MemberProblem(text: problem) }
                if !allowed { MemberProblem(text: tr("only_owner_can_change")) }
                Card { Text("admin_can_see_everyones")
                    .foregroundStyle(Brand.ink) }
            } else {
                EmptyState(title: tr("member_not_found"), message: "", symbol: "person.crop.circle.badge.questionmark")
            }
        }
        .confirmationDialog("give_up_your_own", isPresented: Binding(get: { pendingSelf != nil }, set: { if !$0 { pendingSelf = nil } }),
                            titleVisibility: .visible) {
            if let r = pendingSelf { Button(tr("change_to_value", L(r.title)), role: .destructive) { apply(r) } }
            Button("keep_admin_role", role: .cancel) {}
        } message: { Text("you_will_not_be") }
    }

    private func apply(_ r: UserRole) {
        guard env.session.role.canChangeRoles else { return }
        env.members.bind(env)
        Task {
            problem = await env.members.changeRole(id, r)
            // Changing your own role also changes this device.
            if problem == nil, id == env.session.userId { env.session.role = r }
            if problem == nil { A11y.announce(tr("a11y_role_changed_to_value", L(r.title))) }
        }
    }
}

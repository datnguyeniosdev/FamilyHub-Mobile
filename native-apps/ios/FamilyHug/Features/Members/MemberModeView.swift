import SwiftUI

/// G05 Style for one person: looks only, never permissions. Applies at once; for yourself it also changes this device.
struct MemberModeView: View {
    let id: String
    @Environment(AppEnvironment.self) private var env
    @State private var problem: String?

    var body: some View {
        let isMe = id == env.session.userId
        let m = env.members.member(id)
        // Only an admin or guardian edits someone else; anyone edits themselves.
        let allowed = isMe || env.session.role.canAddMembers
        Page(title: tr("interface_style")) {
            if let m {
                Text(isMe ? tr("pick_style_that_suits")
                          : tr("pick_style_for_value", m.name))
                    .font(.body).foregroundStyle(Brand.ink)
                MemberModePicker(current: m.mode, enabled: allowed) { mode in
                    env.members.bind(env)
                    Task {
                        problem = await env.members.changeMode(id, mode)
                        if problem == nil, isMe { env.session.style = mode }
                        if problem == nil { A11y.announce(tr("a11y_style_changed_to_value", memberModeTitle(mode))) }
                    }
                }
                if let problem { MemberProblem(text: problem) }
                if !allowed { MemberProblem(text: tr("only_owner_or_guardian_can_change")) }
            } else {
                EmptyState(title: tr("member_not_found"), message: "", symbol: "person.crop.circle.badge.questionmark")
            }
        }
    }
}

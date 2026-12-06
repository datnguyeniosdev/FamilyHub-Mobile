import SwiftUI

/// G02 Member detail: call, sign-in code, role (G04), style (G05), that person's notification preferences, remove.
struct MemberSettingsView: View {
    let id: String
    /// Inside the right pane of a wide layout: no Back, no bar title.
    var embedded = false
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var confirmRemove = false
    @State private var problem: String?

    var body: some View {
        MembersPage(title: tr("member_details"), embedded: embedded) {
            if let m = env.members.member(id) { content(m) }
            else { EmptyState(title: tr("member_not_found"), message: "", symbol: "person.crop.circle.badge.questionmark") }
        }
        .onAppear { if !embedded { A11y.screenChanged() } }
    }

    @ViewBuilder private func content(_ m: MemberRecord) -> some View {
        let role = env.session.role
        let isMe = m.id == env.session.userId
        Card(tint: Brand.sage) {
            HStack(spacing: 14) {
                AvatarView(name: m.name, size: 64)
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.name).font(.title2.weight(.bold)).foregroundStyle(Brand.ink).a11yHeading()
                    Text(m.phone).foregroundStyle(Brand.inkSecondary).accessibilityLabel(spokenPhone(m.phone))
                }
            }
            .accessibilityElement(children: .combine)
        }
        // Calling opens the OS dialer; it never claims the call connected.
        Button { if let u = URL(string: "tel:\(m.phone)") { openURL(u) } } label: { Label(tr("call_value", m.name), systemImage: "phone") }
            .buttonStyle(PrimaryButtonStyle()).accessibilityHint(tr("a11y_opens_phone_app"))
        SectionTitle(tr("permissions_and_style"))
        if role.canAddMembers && !isMe {
            SettingRow(title: tr("sign_in_code"), subtitle: tr("one_time_code_no"), symbol: "key") { router.push(.pairMember(m.id)) }
        }
        SettingRow(title: tr("permissions"), subtitle: m.role.title, symbol: "shield",
                   onTap: role.canChangeRoles ? { router.push(.memberRole(m.id)) } : nil)
        // Personal settings are never changed behind someone's back: only an admin or guardian edits another person's style and notifications.
        if role.canAddMembers || isMe {
            SettingRow(title: tr("interface_style"), subtitle: memberModeTitle(m.mode), symbol: memberModeSymbol(m.mode)) { router.push(.memberMode(m.id)) }
            SectionTitle(tr("notifications_for_this_person"))
            MemberNotificationPrefsSection(prefs: Binding(get: { env.members.member(id)?.prefs ?? m.prefs },
                                                          set: { env.members.setPrefs(id, $0) }))
        }
        if let problem { MemberProblem(text: problem) }
        if !isMe && role.canRemoveMembers {
            Button { confirmRemove = true } label: {
                Label("remove_from_family", systemImage: "trash").font(.body.weight(.semibold)).foregroundStyle(Brand.emergency)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(Brand.emergency.opacity(0.1), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .padding(.top, 12).accessibilityHint(tr("a11y_asks_again_before_deleting"))
            .confirmationDialog(tr("remove_value_from_family", m.name), isPresented: $confirmRemove, titleVisibility: .visible) {
                Button(tr("delete_value", m.name), role: .destructive) { remove(m) }
                Button("keep", role: .cancel) {}
            } message: { Text("you_can_undo_right") }
        }
    }

    private func remove(_ m: MemberRecord) {
        env.members.bind(env)
        Task {
            if let err = await env.members.removeMember(m.id, currentUserId: env.session.userId) { problem = err }
            else if !embedded { dismiss() }
        }
    }
}

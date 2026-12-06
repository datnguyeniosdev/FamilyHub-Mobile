import SwiftUI

/// Row that does something destructive (sign out, leave, delete). Same size as `SettingRow`.
struct DestructiveRow: View {
    let title: String
    var subtitle: String? = nil
    let symbol: String
    var hint: String? = nil
    let action: () -> Void
    @Environment(\.uiStyle) private var style
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.title3).foregroundStyle(Brand.emergency).frame(width: 40, height: 40)
                    .background(Brand.emergency.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous)).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L(title)).font(.body.weight(.semibold)).foregroundStyle(Brand.emergency)
                    if let subtitle { Text(L(subtitle)).font(.subheadline).foregroundStyle(Brand.inkSecondary).multilineTextAlignment(.leading) }
                }
                Spacer(minLength: 8)
            }
            .padding(.horizontal, 16).padding(.vertical, 8).frame(minHeight: style == .senior ? 88 : 60)
            .background(Brand.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Brand.ink.opacity(0.08)))
        }
        .buttonStyle(.plain)
        .accessibilityHint(hint.map(L) ?? "")
    }
}

/// A switch row. `locked` shows it on and not changeable (SOS alerts).
struct ToggleRow: View {
    let title: String
    var subtitle: String? = nil
    @Binding var isOn: Bool
    var locked = false
    @Environment(\.uiStyle) private var style
    var body: some View {
        // A locked switch stays on. It is not "disabled" so VoiceOver can try it and hear WHY it cannot change.
        Toggle(isOn: locked ? Binding(get: { true }, set: { _ in A11y.announce(tr("a11y_always_on_cannot_be")) }) : $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(L(title)).font(.body.weight(.semibold)).foregroundStyle(Brand.ink)
                if let subtitle { Text(L(subtitle)).font(.subheadline).foregroundStyle(Brand.inkSecondary) }
            }
        }
        .tint(Brand.primary)
        .padding(.horizontal, 16).padding(.vertical, 8).frame(minHeight: style == .senior ? 88 : 60)
        .background(Brand.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Brand.ink.opacity(0.08)))
        .accessibilityHint(locked ? tr("a11y_always_on_cannot_be") : "")
    }
}

func styleTitle(_ s: UIStyle) -> String { switch s { case .standard: tr("standard"); case .senior: tr("senior"); case .kids: tr("kids") } }

/// L01 Profile hub (Settings tab). Everything personal is one row away; family management by role.
struct ProfileView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @State private var showHistory = false

    var body: some View {
        let s = env.session
        // Family name from the server (dashboard overview, else the members list); empty until loaded.
        let family = [env.family.overview(s.familyId).name, env.members.familyName].first { !$0.isEmpty } ?? ""
        let unread = env.activity.unreadCount(familyId: s.familyId, userId: s.userId, role: s.role)
        FHPage(title: tr("settings_title")) {
            Card(tint: Brand.sage) {
                HStack(spacing: 14) {
                    AvatarView(name: s.displayName, size: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(s.displayName).font(.title3.weight(.bold)).foregroundStyle(Brand.ink)
                        if !family.isEmpty { Text(family).foregroundStyle(Brand.inkSecondary) }
                        Label(L(s.role.title), systemImage: "shield").font(.subheadline.weight(.semibold)).foregroundStyle(Brand.primary)
                    }
                }
            }
            .accessibilityElement(children: .combine)
            SectionTitle(tr("mine"))
            SettingNav(title: tr("notifications"), subtitle: unread > 0 ? tr("value_unread", unread) : tr("no_new_messages"), symbol: "tray") { router.push(.inbox) }
            SettingNav(title: tr("edit_profile"), symbol: "pencil") { router.push(.profileEdit) }
            SettingNav(title: tr("interface_style"), subtitle: styleTitle(s.style), symbol: "slider.horizontal.3") { router.push(.modeSettings) }
            SettingNav(title: tr("accessibility"), subtitle: tr("text_size_haptics_motion"), symbol: "eye") { router.push(.accessibility) }
            SettingNav(title: tr("notification_settings"), symbol: "bell") { router.push(.notificationSettings) }
            SettingNav(title: tr("emergency_contacts"), symbol: "phone") { router.push(.contacts) }
            if env.settings.serverConnected {
                if s.role.canChangeRoles {
                    SettingNav(title: tr("nearby_helpers"), subtitle: tr("alert_neighbour_when_your"), symbol: "shield") { router.push(.sosEscalation) }
                }
                SettingNav(title: tr("i_am_nearby_helper"), subtitle: tr("accept_role_with_familys"), symbol: "person.2") { router.push(.sosHelper) }
            }
            SettingNav(title: tr("emergency_help"), subtitle: tr("call_115_call_relative"), symbol: "sos") { router.push(.emergency) }
            SettingNav(title: tr("language"), subtitle: L(env.language.choice.title), symbol: "globe") { router.push(.language) }
            SettingNav(title: tr("plan"), subtitle: env.subscription.planTitle, symbol: "star") { router.push(.subscription) }
            SettingNav(title: tr("privacy"), symbol: "lock") { router.push(.privacy) }
            if s.role.seesFamily {
                // Members have History as a tab; the family side reaches it from here.
                SettingNav(title: tr("history"), symbol: "clock") { showHistory = true }
                SectionTitle(tr("manage_family"))
                SettingNav(title: tr("switch_family"), symbol: "arrow.left.arrow.right") { router.push(.familySwitch) }
                if s.role.canAddMembers { SettingNav(title: tr("invite_members"), symbol: "square.and.arrow.up") { router.push(.inviteMember) } }
            }
            DestructiveRow(title: tr("sign_out"), symbol: "rectangle.portrait.and.arrow.right") {
                // Live: revoke the session on the server first, then clear it here.
                if env.live { Task { await env.auth.logout(session: s) } } else { s.signOut() }
            }.padding(.top, 12)
        }
        .navigationDestination(isPresented: $showHistory) { HistoryView() }
    }
}

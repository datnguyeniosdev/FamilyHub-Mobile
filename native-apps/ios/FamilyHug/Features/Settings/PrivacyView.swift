import SwiftUI

/// L06 Privacy: lock-screen content, read receipts, export, transfer, leave family, delete account.
struct PrivacyView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @State private var copied = false
    @State private var blocked = false
    @State private var confirmLeave = false
    @State private var confirmDelete = false
    @State private var password = ""
    @State private var busy = false
    @State private var askPassword = false
    @State private var error: String?

    var body: some View {
        @Bindable var st = env.settings
        let s = env.session
        FHPage(title: tr("privacy")) {
            ToggleRow(title: tr("hide_content_on_lock"), subtitle: tr("notifications_only_show_family"), isOn: $st.hideLockScreenContent)
            ToggleRow(title: tr("let_family_know_i"), subtitle: tr("help_messages_always_send"), isOn: $st.shareReadReceipts)
            SectionTitle(tr("data"))
            if s.role == .admin {
                SettingNav(title: tr("transfer_admin"), subtitle: tr("hand_family_admin_to"), symbol: "arrow.left.arrow.right") { router.push(.transferOwner) }
            }
            SettingRow(title: copied ? tr("your_data_was_copied") : tr("export_my_data"), subtitle: tr("copy_your_profile_and"), symbol: copied ? "checkmark" : "doc.on.doc", onTap: {
                if st.isLive {   // the server's export of my data
                    guard !busy else { return }
                    busy = true
                    Task {
                        if case .success(let json) = await st.exportLive() { UIPasteboard.general.string = json; copied = true; error = nil; A11y.announce(tr("your_data_was_copied")) }
                        else { error = st.lastError; if let error { A11y.announce(error) } }
                        busy = false
                    }
                    return
                }
                #if DEBUG
                let own = env.activity.visible(familyId: s.familyId, userId: s.userId, role: s.role).filter { $0.memberId == s.userId }
                UIPasteboard.general.string = st.exportJSON(name: s.displayName, ownEvents: own); copied = true
                A11y.announce(tr("your_data_was_copied"))
                #else
                error = tr("could_not_reach_server"); A11y.announce(tr("could_not_reach_server"))   // no server: never a fake export
                #endif
            })
            .a11yRow(copied ? tr("your_data_was_copied") : tr("export_my_data"), value: tr("copy_your_profile_and"), hint: tr("a11y_copies_to_clipboard"), button: true)
            if let error { Text(L(error)).font(.subheadline).foregroundStyle(Brand.emergency) }
            DestructiveRow(title: tr("leave_family"), subtitle: tr("you_will_no_longer"), symbol: "rectangle.portrait.and.arrow.right", hint: tr("a11y_asks_again_before_leaving")) {
                // The last organizer must hand over before leaving.
                if canLeave(s.userId) { confirmLeave = true } else { blocked = true; A11y.announce(tr("transfer_admin_to_someone")) }
            }
            if blocked { Text("transfer_admin_to_someone").font(.subheadline).foregroundStyle(Brand.emergency) }
            DestructiveRow(title: tr("delete_account"), subtitle: tr("delete_your_profile_and"), symbol: "trash", hint: tr("a11y_asks_again_before_deleting_this")) { confirmDelete = true }
        }
        .confirmationDialog("settings_leave_family", isPresented: $confirmLeave, titleVisibility: .visible) {
            Button("leave_family", role: .destructive) {
                if env.live {
                    // Only after the server accepted (the last organizer is refused with LAST_ORGANIZER).
                    Task { if let e = await env.members.leaveFamily() { error = L(e); A11y.announce(L(e)) } }
                } else { leaveWithoutServer() }
            }
            Button("cancel", role: .cancel) {}
        } message: { Text("you_will_stop_getting") }
        .confirmationDialog("settings_delete_account", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("delete_account", role: .destructive) {
                if st.isLive { password = ""; askPassword = true }
                else {
                    #if DEBUG
                    st.reset(); s.signOut()
                    #else
                    error = tr("could_not_reach_server")   // no server: the account cannot be deleted, and is not pretended to be
                    #endif
                }
            }
            Button("cancel", role: .cancel) {}
        } message: { Text("your_profile_and_settings") }
        .alert("enter_your_password_to", isPresented: $askPassword) {
            SecureField("password", text: $password)
            Button("delete_account", role: .destructive) {
                guard !busy else { return }
                busy = true
                let pw = password; password = ""
                Task {
                    error = await st.deleteAccountLive(password: pw)
                    if let error { A11y.announce(error) }
                    if error == nil { st.reset(); s.signOut() }   // only after the server accepted
                    busy = false
                }
            }
            Button("cancel", role: .cancel) { password = "" }
        }
        .task { if env.live { st.attach(api: env.api) } }
    }

    private func leaveWithoutServer() {
        #if DEBUG
        env.session.hasFamily = false   // demo mode only
        #else
        error = tr("could_not_reach_server")
        #endif
    }

    private func canLeave(_ id: String) -> Bool {
        #if DEBUG
        if !env.live { return env.settings.canLeave(id) }
        #endif
        return env.members.canLeave(id)
    }
}

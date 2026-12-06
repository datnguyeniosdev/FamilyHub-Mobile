import SwiftUI
import UIKit

/// Invite for an existing family (admin or guardian): a code and QR, copy, share, revoke. Created on first open.
struct InviteMemberView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var copied = false
    @State private var confirmRevoke = false

    var body: some View {
        Page(title: tr("invite_members")) {
            if !env.session.role.canAddMembers {
                EmptyState(title: tr("no_permission"), message: tr("only_owner_or_guardian"), symbol: "lock")
            } else if !env.session.familyId.isEmpty {
                // Name from the server (members list or dashboard overview); the invitation itself carries the real one.
                content(Family(id: env.session.familyId,
                               name: [env.members.familyName, env.family.overview(env.session.familyId).name].first { !$0.isEmpty } ?? ""))
            } else {
                EmptyState(title: tr("no_invitations"), message: tr("create_family_first"), symbol: "person.2")
            }
        }
    }

    @ViewBuilder private func content(_ fam: Family) -> some View {
        let store = env.members
        if let i = invite(store, fam) { card(i, fam) }
        else if let e = store.inviteError {
            MemberProblem(text: e)
            Button("try_again") { Task { await store.ensureInvite() } }.buttonStyle(PrimaryButtonStyle())
        } else { ProgressView().frame(maxWidth: .infinity).accessibilityLabel(tr("a11y_loading")).task { env.members.bind(env); await store.ensureInvite() } }
    }

    private func invite(_ store: MembersStore, _ fam: Family) -> MemberInvite? {
        #if DEBUG
        if !env.live { return store.invite(for: fam) }
        #endif
        return store.invites[fam.id]
    }

    @ViewBuilder private func card(_ i: MemberInvite, _ fam: Family) -> some View {
        let store = env.members
        TimelineView(.periodic(from: .now, by: 60)) { tl in
            let dead = i.isDead(tl.date)
            let hours = Int(i.expiresAt.timeIntervalSince(tl.date) / 3600)
            VStack(spacing: 10) {
                Text(i.familyName).font(.title2.weight(.bold)).foregroundStyle(Brand.ink).a11yHeading()
                QRCodeView(text: i.link, label: tr("qr_code_to_join", i.familyName)).opacity(dead ? 0.25 : 1)
                Text(i.code).font(.system(.largeTitle, design: .monospaced).weight(.bold)).kerning(4).foregroundStyle(Brand.ink)
                    .textSelection(.enabled).accessibilityLabel(spokenCode(i.code))
                MemberChip(text: i.revoked ? tr("revoked") : hours <= 0 ? tr("expired") : tr("expires_in_value_h", hours),
                           symbol: dead ? "exclamationmark.triangle" : "clock", late: dead)
            }
            .frame(maxWidth: .infinity).padding(16)
            .background(Brand.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Brand.ink.opacity(0.08)))
            if dead {
                Button("new_code") {
                    copied = false
                    Task { await store.renewInviteAsync(for: fam); if store.inviteError == nil { A11y.announce(tr("a11y_new_code_created")) } }
                }.buttonStyle(PrimaryButtonStyle())
            } else {
                HStack(spacing: 12) {
                    Button { UIPasteboard.general.string = i.code; copied = true; A11y.announce(tr("a11y_code_copied")) } label: {
                        Label(copied ? tr("copied") : tr("copy_code"), systemImage: copied ? "checkmark" : "doc.on.doc")
                    }.buttonStyle(SecondaryButtonStyle())
                    ShareLink(item: tr("join_value_on_family", i.familyName, i.link, i.code)) {
                        Label("share", systemImage: "square.and.arrow.up").font(.headline).foregroundStyle(Brand.onPrimary)
                            .frame(maxWidth: .infinity, minHeight: 52).background(Brand.primary, in: Capsule())
                    }
                }
                Button { confirmRevoke = true } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Label("revoke_this_code", systemImage: "trash").font(.body.weight(.semibold)).foregroundStyle(Brand.emergency)
                        Text("anyone_who_has_not").font(.subheadline).foregroundStyle(Brand.inkSecondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading).padding(.horizontal, 16)
                    .background(Brand.emergency.opacity(0.1), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .confirmationDialog("revoke_invite_code", isPresented: $confirmRevoke, titleVisibility: .visible) {
                    Button("revoke", role: .destructive) {
                        Task { await store.revokeInviteAsync(familyId: fam.id); if store.inviteError == nil { A11y.announce(tr("a11y_invite_code_revoked")) } }
                    }
                    Button("keep", role: .cancel) {}
                } message: { Text("people_who_have_not") }
            }
            if let e = store.inviteError { MemberProblem(text: e) }
        }
    }
}

import SwiftUI
import UIKit

/// Admin: a one-time sign-in code for one person. Make a new one or sign the person out, in place.
struct PairMemberView: View {
    let id: String
    @Environment(AppEnvironment.self) private var env
    @State private var revoked = false
    @State private var copied = false
    @State private var confirmSignOut = false
    @State private var problem: String?

    var body: some View {
        Page(title: tr("sign_in_code")) {
            if !env.session.role.canAddMembers {
                EmptyState(title: tr("no_permission"), message: tr("only_owner_or_guardian_can"), symbol: "lock")
            } else if let m = env.members.member(id) {
                content(m)
            } else {
                EmptyState(title: tr("member_not_found"), message: "", symbol: "person.crop.circle.badge.questionmark")
            }
        }
        .task { env.members.bind(env); await env.members.loadDevices() }
    }

    @ViewBuilder private func content(_ m: MemberRecord) -> some View {
        let store = env.members
        Text(tr("sign_in_for_value", m.name)).font(.title2.weight(.bold)).foregroundStyle(Brand.ink).a11yHeading()
        Text(tr("open_family_hug_on", m.name))
            .foregroundStyle(Brand.ink)
        if let c = store.pairCodes[id] {
            // Re-evaluate the countdown every 15 s.
            TimelineView(.periodic(from: .now, by: 15)) { tl in
                let live = c.expiresAt > tl.date
                let mins = Int((c.expiresAt.timeIntervalSince(tl.date) / 60).rounded(.up))
                VStack(spacing: 10) {
                    QRCodeView(text: c.link, label: tr("sign_in_qr_code", m.name)).opacity(live ? 1 : 0.25)
                    Text(c.code).font(.system(.largeTitle, design: .monospaced).weight(.bold)).kerning(6).foregroundStyle(Brand.ink)
                        .textSelection(.enabled).accessibilityLabel(spokenCode(c.code))
                    MemberChip(text: live ? tr("value_min_left_one", mins) : tr("expired"), symbol: live ? "clock" : "exclamationmark.triangle", late: !live)
                    if live {
                        Button { UIPasteboard.general.string = c.code; copied = true; A11y.announce(tr("a11y_code_copied")) } label: {
                            Label(copied ? tr("copied") : tr("copy_code"), systemImage: copied ? "checkmark" : "doc.on.doc")
                        }.buttonStyle(SecondaryButtonStyle())
                    } else {
                        Button("new_code") { make(m.id) }.buttonStyle(PrimaryButtonStyle())
                    }
                }
                .frame(maxWidth: .infinity).padding(16)
                .background(Brand.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Brand.ink.opacity(0.08)))
            }
        } else {
            Button("create_sign_in_code") { make(m.id) }.buttonStyle(PrimaryButtonStyle())
        }
        if let problem { MemberProblem(text: problem) }
        SectionTitle(tr("devices"))
        Card {
            Text(revoked ? tr("value_was_signed_out", m.name)
                 : store.hasDevice(id) ? tr("value_is_signed_in", m.name)
                 : tr("value_is_not_signed", m.name)).foregroundStyle(Brand.ink)
        }
        if store.hasDevice(id) {
            Button(tr("sign_out_value_s", m.name)) { confirmSignOut = true }.buttonStyle(SecondaryButtonStyle())
                .confirmationDialog(tr("sign_value_out_every", m.name), isPresented: $confirmSignOut, titleVisibility: .visible) {
                    Button("sign_out", role: .destructive) {
                        Task {
                            problem = await store.revokeDeviceAsync(id); revoked = problem == nil
                            if revoked { A11y.announce(tr("value_was_signed_out", m.name)) }
                        }
                    }
                    Button("cancel", role: .cancel) {}
                }
        }
    }

    private func make(_ id: String) {
        env.members.bind(env)
        Task {
            problem = await env.members.makePairCode(for: id); revoked = false; copied = false
            if problem == nil { A11y.announce(tr("a11y_new_sign_in_code")) }
        }
    }
}

import SwiftUI
import CoreImage.CIFilterBuiltins
import UIKit

/// C03 Invite members: code, QR, copy / share, expiry, revoke. Share copies (no share sheet), in place.
struct InviteView: View {
    /// False when an existing admin invites more people: no "continue to personal setup".
    var onboarding = true
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @State private var copied: String?
    @State private var confirmRevoke = false

    var body: some View {
        FormPage(title: tr("invite_members")) {
            ErrorBanner(text: env.setup.error)
            if let i = env.setup.invite { card(i) } else {
                EmptyState(title: tr("no_invitations"), message: tr("create_family_first"), symbol: "envelope")
            }
        } bottom: {
            if let i = env.setup.invite {
                if env.setup.isDead(i) {
                    ActionButton(title: tr("new_code"), loading: env.setup.busy) {
                        Task { await env.setup.renewAsync(); if env.setup.error == nil { A11y.announce(tr("a11y_new_code_created")) } }
                    }
                } else {
                    HStack(spacing: 12) {
                        Button { copy(i.code, "code") } label: {
                            Label(copied == "code" ? tr("copied") : tr("copy_code"), systemImage: copied == "code" ? "checkmark" : "doc.on.doc")
                        }.buttonStyle(SecondaryButtonStyle())
                        Button { copy(tr("join_value_on_family", i.familyName, i.link, i.code), "share") } label: {
                            Label(copied == "share" ? tr("copied") : tr("share"), systemImage: copied == "share" ? "checkmark" : "square.and.arrow.up")
                        }.buttonStyle(PrimaryButtonStyle())
                    }
                }
                if onboarding { Button("continue") { router.push(.setupProfile) }.buttonStyle(SecondaryButtonStyle()) }
            }
        }
    }

    @ViewBuilder private func card(_ i: FamilyInvite) -> some View {
        let dead = env.setup.isDead(i)
        VStack(spacing: 12) {
            Text(i.familyName).font(.title2.weight(.bold)).foregroundStyle(Brand.ink).a11yHeading()
            if let img = Self.qr(i.link) {
                Image(uiImage: img).interpolation(.none).resizable().scaledToFit().frame(width: 180, height: 180)
                    .opacity(dead ? 0.25 : 1).accessibilityLabel(tr("qr_code_to_join", i.familyName))
            }
            Text(i.code).font(.system(.largeTitle, design: .monospaced).weight(.bold)).tracking(4)
                .foregroundStyle(Brand.ink).textSelection(.enabled).accessibilityLabel(spokenCode(i.code))
            Label(i.revoked ? tr("revoked") : left(i), systemImage: dead ? "exclamationmark.triangle.fill" : "clock")
                .font(.footnote.weight(.semibold)).foregroundStyle(dead ? Brand.emergency : Brand.primary)
        }
        .frame(maxWidth: .infinity).padding(20)
        .background(Brand.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Brand.ink.opacity(0.08)))
        if !dead {
            SettingRow(title: tr("revoke_this_code"), subtitle: tr("anyone_who_has_not"), symbol: "trash") {
                confirmRevoke = true
            }
            .confirmationDialog("revoke_invite_code", isPresented: $confirmRevoke, titleVisibility: .visible) {
                Button("revoke", role: .destructive) {
                    Task { await env.setup.revokeAsync(); if env.setup.error == nil { A11y.announce(tr("a11y_invite_code_revoked")) } }
                }
                Button("keep", role: .cancel) {}
            } message: { Text("people_who_have_not") }
        }
    }

    private func left(_ i: FamilyInvite) -> String {
        let h = Int(i.expiresAt.timeIntervalSince(env.setup.now()) / 3600)
        return h <= 0 ? tr("expired") : tr("expires_in_value_h", h)
    }

    private func copy(_ text: String, _ tag: String) {
        UIPasteboard.general.string = text
        copied = tag
        A11y.announce(tag == "code" ? tr("a11y_code_copied") : tr("a11y_invitation_copied")) 
        Task { try? await Task.sleep(for: .seconds(2)); if copied == tag { copied = nil } }
    }

    static func qr(_ s: String) -> UIImage? {
        let f = CIFilter.qrCodeGenerator()
        f.message = Data(s.utf8)
        guard let out = f.outputImage?.transformed(by: .init(scaleX: 8, y: 8)),
              let cg = CIContext().createCGImage(out, from: out.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

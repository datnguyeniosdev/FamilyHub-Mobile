import SwiftUI

/// C04 Join by code: wrong / expired errors inline, then preview the family and ask for consent.
struct JoinFamilyView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @State private var code = ""

    var body: some View {
        FormPage(title: tr("join_family")) {
            if let p = env.setup.preview {
                HStack(spacing: 14) {
                    AvatarView(name: p.name, size: 56)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.name).font(.title3.weight(.bold)).foregroundStyle(Brand.ink).a11yHeading()
                        Text(verbatim: tr("value_members_admin_value", p.memberCount, p.adminName)).font(.subheadline)
                            .foregroundStyle(Brand.inkSecondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(16).background(Brand.sage, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .accessibilityElement(children: .combine)
                Card { Text("when_you_join_admin")
                    .font(.subheadline).foregroundStyle(Brand.ink) }
                TextLink(title: tr("enter_another_code")) { env.setup.preview = nil }
            } else {
                FormField(label: tr("invite_code"), text: $code, hint: tr("a11y_example_family_code"), error: env.setup.error,
                          keyboard: .asciiCapable, capitalization: .characters)
                    .submitLabel(.search).onSubmit(check)
                Text("or_scan_qr_code").font(.subheadline)
                    .foregroundStyle(Brand.inkSecondary)
            }
        } bottom: {
            if env.setup.preview == nil {
                ActionButton(title: tr("check_code"), loading: env.setup.busy, action: check)
            } else {
                ActionButton(title: tr("agree_and_join"), loading: env.setup.busy) {
                    Task { if await env.setup.redeem(code) { router.push(.setupProfile) } }
                }
            }
        }
        .onAppear { env.setup.bind(env); env.setup.clearError(); env.setup.preview = nil }
        // The family found replaces the code field in place: say who it is and what to do next.
        .onChange(of: env.setup.preview) { _, p in
            if let p { A11y.announce(tr("a11y_found_value_members_read", p.name, p.memberCount)) }
        }
    }

    private func check() { Task { await env.setup.lookup(code) } }
}

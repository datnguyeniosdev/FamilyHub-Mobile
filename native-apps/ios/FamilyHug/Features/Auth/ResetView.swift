import SwiftUI

/// B04 Reset password. The answer is identical for unknown accounts.
struct ResetView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var id = ""
    @State private var tried = false
    @State private var sent = false

    var body: some View {
        FormPage(title: tr("recover_password")) {
            Text("enter_your_registered_email")
                .font(.body).foregroundStyle(Brand.inkSecondary)
            if sent {
                Label(tr("if_account_exists_instructions", id.trimmingCharacters(in: .whitespaces)),
                      systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.bold)).foregroundStyle(Brand.success).padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Brand.success.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                FormField(label: tr("email_or_phone_number"), text: $id, error: tried ? AuthRules.identifier(id) : nil,
                          keyboard: .emailAddress, content: .username).submitLabel(.send).onSubmit(submit)
            }
            ErrorBanner(text: env.auth.error)
        } bottom: {
            if sent { ActionButton(title: tr("back_to_sign_in")) { dismiss() } }
            else { ActionButton(title: tr("send_instructions"), loading: env.auth.busy, action: submit) }
        }
        .onAppear { env.auth.bind(env); env.auth.clearError() }
        .onChange(of: sent) { _, s in if s { A11y.announce(tr("a11y_if_account_exists_instructions")) } }
    }

    private func submit() {
        tried = true
        guard AuthRules.identifier(id) == nil else { return }
        Task { sent = await env.auth.reset(id) }
    }
}

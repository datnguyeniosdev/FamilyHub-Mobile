import SwiftUI

/// B03 Login. A wrong password shows an inline banner, not a dialog.
struct LoginView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @State private var id = ""
    @State private var pw = ""
    @State private var tried = false
    @FocusState private var focus: Int?

    var body: some View {
        FormPage(title: tr("sign_in")) {
            ErrorBanner(text: env.auth.error)
            FormField(label: tr("email_or_phone_number"), text: $id, error: tried ? AuthRules.identifier(id) : nil,
                      keyboard: .emailAddress, content: .username)
                .focused($focus, equals: 0).submitLabel(.next).onSubmit { focus = 1 }
            FormField(label: tr("password"), text: $pw, error: tried && pw.isEmpty ? tr("enter_password") : nil,
                      secure: true, content: .password)
                .focused($focus, equals: 1).submitLabel(.go).onSubmit(submit)
            TextLink(title: tr("forgot_password")) { router.push(.reset) }
            TextLink(prefix: tr("no_account"), title: tr("create_one")) { router.pop(); router.push(.register) }
        } bottom: {
            ActionButton(title: tr("sign_in"), loading: env.auth.busy, action: submit)
        }
        .onAppear { env.auth.bind(env); env.auth.clearError() }
    }

    private func submit() {
        tried = true
        guard AuthRules.identifier(id) == nil, !pw.isEmpty else { return }
        focus = nil
        Task { await env.auth.login(id, pw, session: env.session) }
    }
}

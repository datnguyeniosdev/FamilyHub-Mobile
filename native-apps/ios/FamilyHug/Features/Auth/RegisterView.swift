import SwiftUI

/// B02 Register. Success signs in with no family yet, so the Gate shows family setup.
struct RegisterView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @State private var name = ""
    @State private var id = ""
    @State private var pw = ""
    @State private var tried = false
    @FocusState private var focus: Int?

    var body: some View {
        FormPage(title: tr("create_account")) {
            ErrorBanner(text: env.auth.error)
            FormField(label: tr("your_name"), text: $name, error: tried ? AuthRules.name(name) : nil, content: .name)
                .focused($focus, equals: 0).submitLabel(.next).onSubmit { focus = 1 }
            FormField(label: tr("email_or_phone_number"), text: $id, error: tried ? AuthRules.identifier(id) : nil,
                      keyboard: .emailAddress, content: .username)
                .focused($focus, equals: 1).submitLabel(.next).onSubmit { focus = 2 }
            FormField(label: tr("password"), text: $pw, help: tr("at_least_8_characters"), error: tried ? AuthRules.password(pw) : nil,
                      secure: true, content: .newPassword)
                .focused($focus, equals: 2).submitLabel(.go).onSubmit(submit)
            TextLink(prefix: tr("have_account"), title: tr("sign_in")) { router.pop(); router.push(.login) }
        } bottom: {
            ActionButton(title: tr("create_account"), loading: env.auth.busy, action: submit)
        }
        .onAppear { env.auth.bind(env); env.auth.clearError() }
    }

    private func submit() {
        tried = true
        guard AuthRules.name(name) == nil, AuthRules.identifier(id) == nil, AuthRules.password(pw) == nil else { return }
        focus = nil
        Task { await env.auth.register(name: name, id: id, password: pw, session: env.session) }
    }
}

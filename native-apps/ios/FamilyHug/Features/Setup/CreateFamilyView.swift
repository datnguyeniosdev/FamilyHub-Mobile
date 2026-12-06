import SwiftUI

/// C02 Create family.
struct CreateFamilyView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @State private var name = ""
    @State private var tried = false

    var body: some View {
        FormPage(title: tr("create_family")) {
            FormField(label: tr("family_name"), text: $name, hint: tr("a11y_example_family_name"),
                      error: tried ? SetupRules.familyName(name) : env.setup.error)
                .submitLabel(.done).onSubmit(submit)
            Text("you_can_change_your").font(.subheadline).foregroundStyle(Brand.inkSecondary)
        } bottom: {
            ActionButton(title: tr("create_family"), loading: env.setup.busy, action: submit)
        }
        .onAppear { env.setup.bind(env); env.setup.clearError() }
    }

    private func submit() {
        tried = true
        guard SetupRules.familyName(name) == nil else { return }
        Task { if await env.setup.create(name) { router.push(.setupInvite) } }
    }
}

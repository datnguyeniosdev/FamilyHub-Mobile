import SwiftUI

/// L02 Edit profile: name and phone, with a sticky Save.
struct ProfileEditView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var phone = ""
    @State private var tried = false
    @State private var saving = false
    @State private var error: String?

    private var nameError: String? { ContactRules.name(name) }
    private var phoneError: String? { phone.trimmingCharacters(in: .whitespaces).isEmpty ? nil : ContactRules.phone(phone) }

    var body: some View {
        FHPage(title: tr("edit_profile")) {
            AvatarView(name: name.isEmpty ? "?" : name, size: 88).frame(maxWidth: .infinity)
            Field(label: tr("display_name"), text: $name, error: tried ? nameError : nil)
            Field(label: tr("phone_number_optional"), text: $phone, error: tried ? phoneError : nil, phonePad: true)
            // The server has no phone field on the account: say so instead of implying it was saved there.
            Text("phone_stays_on_this_phone").font(.footnote).foregroundStyle(Brand.inkSecondary)
            if let error { Text(L(error)).font(.subheadline).foregroundStyle(Brand.emergency).accessibilityAddTraits(.updatesFrequently) }
        }
        .safeAreaInset(edge: .bottom) {
            Button(action: save) { if saving { ProgressView().tint(Brand.onPrimary) } else { Text("save") } }
                .buttonStyle(PrimaryButtonStyle()).disabled(saving).padding(.horizontal, 20).padding(.vertical, 8).background(Brand.page)
        }
        .onAppear { name = env.session.displayName; phone = env.settings.phone }
    }

    private func save() {
        tried = true
        guard nameError == nil, phoneError == nil, !saving else { return }
        saving = true; error = nil
        Task {
            // PATCH /me first: "saved" only after the server answered 200. A failure keeps the form open and says why.
            let failure = await env.auth.updateName(name, session: env.session)
            saving = false
            if let failure { error = failure; A11y.announce(failure); return }
            env.settings.phone = phone.trimmingCharacters(in: .whitespaces)   // local only: no server field
            A11y.announce(tr("a11y_profile_saved"))
            dismiss()
        }
    }
}

/// Labelled text field with an inline error.
struct Field: View {
    let label: String
    @Binding var text: String
    var error: String? = nil
    var phonePad = false
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L(label)).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.inkSecondary)
            TextField(L(label), text: $text).keyboardType(phonePad ? .phonePad : .default).textContentType(phonePad ? .telephoneNumber : .name)
                .padding(.horizontal, 14).frame(minHeight: 52).foregroundStyle(Brand.ink)
                .background(Brand.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(error == nil ? Brand.ink.opacity(0.15) : Brand.emergency, lineWidth: error == nil ? 1 : 2))
                .accessibilityHint(error.map(L) ?? "")
            if let error { Text(L(error)).font(.footnote).foregroundStyle(Brand.emergency) }
        }
        .onChange(of: error) { _, e in if let e { A11y.announce(e) } }   // a blind user cannot see the red line appear
    }
}

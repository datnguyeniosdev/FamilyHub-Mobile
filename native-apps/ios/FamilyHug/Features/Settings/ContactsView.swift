import SwiftUI

/// L05 Emergency contacts: the first one is primary and is what Home call buttons dial. Remove has Undo.
struct ContactsView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var name = ""
    @State private var phone = ""
    @State private var tried = false
    @State private var error: String?
    @State private var removed: (c: EmergencyContact, index: Int)?

    var body: some View {
        let st = env.settings
        FHPage(title: tr("emergency_contacts")) {
            Text("first_number_is_main").font(.body).foregroundStyle(Brand.ink)
            if st.contacts.isEmpty {
                Card { Text("no_contacts_yet_add").foregroundStyle(Brand.ink) }
            }
            ForEach(Array(st.contacts.enumerated()), id: \.element.phone) { i, c in
                SettingRow(title: c.name, subtitle: i == 0 ? tr("value_main_number", c.phone) : c.phone, avatarName: c.name) {
                    HStack(spacing: 0) {
                        if i > 0 {
                            Button { makePrimary(c) } label: { Image(systemName: "star").frame(width: 44, height: 48) }
                                .accessibilityLabel(tr("make_value_main_number", c.name))
                        }
                        Button { remove(c, at: i) } label: { Image(systemName: "trash").frame(width: 44, height: 48) }
                            .foregroundStyle(Brand.emergency).accessibilityLabel(tr("delete_value", c.name))
                    }
                    .buttonStyle(.borderless)
                }
                // One element per contact; the star and the bin are VoiceOver actions on it (swipe up or down).
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(c.name)
                .accessibilityValue(i == 0 ? tr("a11y_value_main_number", c.phone) : c.phone)
                .accessibilityAction(named: Text(tr("delete_value", c.name))) { remove(c, at: i) }
                .accessibilityActions { if i > 0 { Button(tr("make_value_main_number", c.name)) { makePrimary(c) } } }
            }
            SectionTitle(tr("add_contact"))
            Field(label: tr("name"), text: $name, error: tried ? ContactRules.name(name) : nil)
            Field(label: tr("phone_number"), text: $phone, error: (tried ? ContactRules.phone(phone) : nil) ?? error, phonePad: true)
            Button { add() } label: { Label("add_contact", systemImage: "plus") }.buttonStyle(PrimaryButtonStyle())
        }
        .overlay(alignment: .bottom) {
            if let r = removed {
                UndoBanner(text: tr("value_removed", r.c.name)) {
                    st.insertContact(r.c, at: r.index); removed = nil
                    A11y.announce(tr("a11y_value_restored", r.c.name))
                }
            }
        }
    }

    private func add() {
        tried = true; error = nil
        guard ContactRules.name(name) == nil, ContactRules.phone(phone) == nil else { return }
        let added = name.trimmingCharacters(in: .whitespaces)
        error = env.settings.addContact(.init(name: added, phone: phone.trimmingCharacters(in: .whitespaces)))
        if error == nil { name = ""; phone = ""; tried = false; A11y.announce(tr("value_added", added)) }
        else if let error { A11y.announce(error) }
    }
    private func makePrimary(_ c: EmergencyContact) {
        env.settings.makePrimary(c)
        A11y.announce(tr("a11y_value_is_now_main", c.name))
    }
    /// The bin: removed at once, Undo stays for 6 seconds, and the removal is spoken with the way back.
    private func remove(_ c: EmergencyContact, at i: Int) {
        env.settings.removeContact(c); removed = (c, i); autoDismiss(c)
        A11y.announce(tr("a11y_value_deleted_choose_undo", c.name))
    }
    private func autoDismiss(_ c: EmergencyContact) {
        Task { try? await Task.sleep(for: .seconds(6)); if removed?.c == c { removed = nil } }
    }
}

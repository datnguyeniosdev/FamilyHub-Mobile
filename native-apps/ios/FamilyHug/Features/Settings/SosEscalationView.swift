import SwiftUI

/// Organizer: when the family does not answer an SOS, optionally tell the nearby helpers they chose.
/// Off by default, needs each person's consent and helpers who accepted. Never uses GPS. Needs the server.
struct SosEscalationView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var saved = false
    @State private var name = ""
    @State private var error: String?
    @State private var busy = false
    private let intervals = [(120, tr("2_minutes")), (180, tr("3_minutes")), (300, tr("5_minutes")), (600, tr("10_minutes"))]

    var body: some View {
        @Bindable var st = env.settings
        FHPage(title: tr("nearby_helpers")) {
            if !st.serverConnected {
                EmptyState(title: tr("server_connection_needed"), message: tr("this_feature_only_works"), symbol: "wifi.slash")
            } else {
                Text("if_your_relative_has")
                    .foregroundStyle(Brand.ink)
                ToggleRow(title: tr("alert_nearby_helpers"), subtitle: tr("only_when_your_relative"), isOn: Binding(get: { st.escalate }, set: { st.escalate = $0; saved = false }))
                if st.escalate {
                    SectionTitle(tr("wait_between_sends"))
                    Picker("wait_between_sends", selection: Binding(get: { st.escalateSeconds }, set: { st.escalateSeconds = $0; saved = false })) {
                        ForEach(intervals, id: \.0) { Text(L($0.1)).tag($0.0) }
                    }.pickerStyle(.segmented)
                    Field(label: tr("address_for_helpers_optional"), text: Binding(get: { st.escalateAddress }, set: { st.escalateAddress = $0; saved = false }))
                    Text("address_is_only_shown").font(.subheadline).foregroundStyle(Brand.inkSecondary)
                }
                Button {
                    guard !busy else { return }
                    busy = true
                    Task { error = await st.savePolicy(); saved = error == nil; busy = false; A11y.announce(error ?? tr("saved")) }
                } label: { Label(saved ? tr("saved") : tr("save"), systemImage: saved ? "checkmark" : "tray.and.arrow.down") }.buttonStyle(PrimaryButtonStyle())
                SectionTitle(tr("each_persons_consent"))
                Text("each_person_or_their").font(.subheadline).foregroundStyle(Brand.inkSecondary)
                ForEach(env.members.all.filter { $0.role == .member }) { m in
                    let on = Binding(get: { st.consented.contains(m.id) }, set: { v in Task { error = await st.setConsent(memberId: m.id, agreed: v); if let error { A11y.announce(error) } } })
                    ToggleRow(title: m.name, subtitle: on.wrappedValue ? tr("agreed") : tr("not_agreed"), isOn: on)
                }
                SectionTitle(tr("helpers"))
                if st.isLive {
                    if st.liveHelpers.isEmpty { Card { Text("nobody_yet_add_someone").foregroundStyle(Brand.ink) } }
                    ForEach(st.liveHelpers) { h in
                        SettingRow(title: h.name, subtitle: h.accepted ? tr("role_accepted") : tr("waiting_for_them_to"), avatarName: h.name) {
                            Button { Task { error = await st.revokeHelperLive(h.id); A11y.announce(error ?? tr("a11y_value_removed", h.name)) } } label: { Image(systemName: "trash").frame(width: 48, height: 48) }
                                .foregroundStyle(Brand.emergency).accessibilityLabel(tr("a11y_remove_value", h.name))
                        }
                    }
                }
                #if DEBUG
                if !st.isLive && st.helpers.isEmpty { Card { Text("nobody_yet_add_someone").foregroundStyle(Brand.ink) } }
                if !st.isLive { ForEach(st.helpers, id: \.id) { h in
                    SettingRow(title: h.name, subtitle: h.accepted ? tr("role_accepted") : tr("waiting_for_them_to"), avatarName: h.name) {
                        Button { st.revokeHelper(h.id); A11y.announce(tr("a11y_value_removed", h.name)) } label: { Image(systemName: "trash").frame(width: 48, height: 48) }
                            .foregroundStyle(Brand.emergency).accessibilityLabel(tr("a11y_remove_value", h.name))
                    }
                } }
                #endif
                Field(label: tr("helpers_name"), text: $name)
                Button {
                    if name.trimmingCharacters(in: .whitespaces).isEmpty { error = tr("enter_helpers_name"); A11y.announce(error ?? "") }
                    else if !busy {
                        busy = true
                        Task {
                            let added = name
                            error = await st.addHelperLive(name); if error == nil { name = "" }; busy = false
                            A11y.announce(error ?? tr("a11y_value_added_code_is", added))
                        }
                    }
                } label: { Label("add_helper", systemImage: "plus") }.buttonStyle(SecondaryButtonStyle())
                if let c = st.freshCode {
                    Card {
                        VStack(spacing: 6) {
                            Text(tr("code_for_value", c.name)).font(.subheadline).foregroundStyle(Brand.inkSecondary)
                            Text(c.code).font(.system(size: 32, weight: .bold, design: .monospaced)).kerning(6).foregroundStyle(Brand.ink).textSelection(.enabled)
                                .accessibilityLabel(c.code.map(String.init).joined(separator: " "))   // read letter by letter
                            Text("give_this_code_to").font(.subheadline).foregroundStyle(Brand.inkSecondary).multilineTextAlignment(.center)
                            Button("copy_code") { UIPasteboard.general.string = c.code; A11y.announce(tr("a11y_code_copied")) }.buttonStyle(SecondaryButtonStyle())
                        }.frame(maxWidth: .infinity)
                    }
                }
                if let error { Text(L(error)).foregroundStyle(Brand.emergency) }
            }
        }
        .task {
            if env.live { st.attach(api: env.api); error = await st.loadSos() }
            if env.members.all.isEmpty { await env.members.refresh() }   // the people to ask for consent
        }
    }
}

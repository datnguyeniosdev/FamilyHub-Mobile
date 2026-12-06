import SwiftUI

/// J01 Emergency access. Calling and asking the family for help are different things and kept apart:
/// a call opens the system dialer and never claims it connected; "Cần giúp" tells the family, nobody else.
struct EmergencyView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @Environment(\.openURL) private var openURL
    /// The same model as Home's Help button: POST /emergency/requests, honest states, Live Activity after the server accepted.
    @State private var help = HelpModel.make()

    var body: some View {
        let contacts = env.settings.contacts
        let sos = help.state
        FHPage(title: tr("emergency_help")) {
            SectionTitle(tr("call"))
            CallButton(title: tr("call_115"), phone: "115", danger: true)
            Text("not_replacement_for_emergency").font(.subheadline).foregroundStyle(Brand.inkSecondary)
            SectionTitle(tr("call_family"))
            if contacts.isEmpty {
                EmptyState(title: tr("no_contacts"), message: tr("add_at_least_one"), symbol: "phone")
                Button { router.push(.contacts) } label: { Label("add_contact", systemImage: "plus") }.buttonStyle(SecondaryButtonStyle())
            }
            ForEach(contacts, id: \.phone) { c in
                SettingRow(title: c.name, subtitle: c.phone, avatarName: c.name, onTap: { if let u = Dialer.url(c.phone) { openURL(u) } }) {
                    Image(systemName: "phone.fill").foregroundStyle(Brand.primary).accessibilityHidden(true)
                }
                .a11yRow(tr("call_value", c.name), value: c.phone, hint: tr("a11y_opens_phone_app_nothing"), button: true)
            }
            SectionTitle(tr("ask_for_help"))
            Text("tell_whole_family_you").font(.subheadline).foregroundStyle(Brand.inkSecondary)
            sosButton(sos)
            if case .sent = sos { Text("nobody_has_confirmed_reading").font(.subheadline).foregroundStyle(Brand.inkSecondary) }
        }
    }

    /// One tap, in place; the same button reports sending / sent / failed. A failure is never queued or replayed.
    private func sosButton(_ sos: HelpModel.State) -> some View {
        let (label, sub, symbol): (String, String?, String) = switch sos {
        case .idle: (tr("need_help"), nil, "sos")
        case .sending: (tr("sending_progress"), nil, "sos")
        case .failed: (tr("could_not_send"), tr("call_directly_or_tap"), "sos")
        case .sent(let d): (tr("family_notified"), help.statusLine.map { L($0) } ?? tr("at_value", FHTime.hm(d)), "checkmark")
        }
        let sent: Bool = { if case .sent = sos { return true }; return false }()
        return Button { Task { if env.live { help.attach(api: env.api) }; await help.send() } } label: {
            VStack(spacing: 2) {
                Label(label, systemImage: symbol)
                if let sub { Text(sub).font(.footnote) }
            }
        }
        .buttonStyle(DangerButtonStyle()).disabled(sos == .sending || sent)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sub.map { "\(label). \($0)" } ?? label)
        // Different from "Gọi 115": this only tells the family. It does not call or notify emergency services.
        .accessibilityHint(sos == .idle || sos == .failed ? tr("a11y_tells_your_family_you") : "")
        .accessibilityAddTraits(.isButton)
        .onChange(of: sos) { _, st in if let t = HomeA11y.helpAnnouncement(st) { A11y.announce(t) } }
        .task(id: help.requestId) { await help.pollStatus() }
    }
}

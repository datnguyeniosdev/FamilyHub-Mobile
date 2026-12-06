import SwiftUI

/// D02 Member status detail. Call opens the dialer (never claims a connection); Remind is one tap and updates in place.
struct MemberStatusView: View {
    let id: String
    var embedded = false
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @Environment(\.openURL) private var openURL

    var body: some View {
        Page(title: tr("status_details")) {
            if let m = env.family.overview(env.session.familyId).member(id) { content(m) }
            else { EmptyState(title: tr("member_not_found"), message: "", symbol: "person.crop.circle.badge.questionmark") }
        }
        .task { env.family.attach(api: env.api); await env.family.loadIfNeeded(env.session.familyId) }
        .onAppear { if !embedded { A11y.screenChanged() } }
    }

    @ViewBuilder private func content(_ m: DashMember) -> some View {
        let r = env.family.reminder(m.id)
        let canRemind = env.session.role.canRemind
        Card(tint: Brand.sage) {
            HStack(spacing: 14) {
                AvatarView(name: m.name, size: 64)
                VStack(alignment: .leading, spacing: 4) {
                    Text(m.name).font(.title2.weight(.bold)).foregroundStyle(Brand.ink).a11yHeading()
                    Text(verbatim: "\(L(m.question)) · \(m.timeLabel)").font(.subheadline).foregroundStyle(Brand.ink)
                    FamilyStatusPill(m).padding(.top, 2)
                    if m.status == .overdue {
                        Text(verbatim: tr("family_overdue_value", overdueLabel(m.overdueMinutes), m.level.text)).font(.subheadline.weight(.semibold))
                            .foregroundStyle(Brand.ink)
                    }
                }
            }
            .accessibilityElement(children: .combine)
        }
        Button { if let u = URL(string: "tel:\(m.phone)") { openURL(u) } } label: { Label(tr("call_value", m.name), systemImage: "phone") }
            .buttonStyle(PrimaryButtonStyle()).padding(.top, 4)
            .accessibilityHint(tr("a11y_opens_phone_app"))
        Button { Task { await env.family.remind(m.id) } } label: {
            Label(remindLabel(r), systemImage: r.state == .sent ? "checkmark" : "bell")
        }
        .buttonStyle(SecondaryButtonStyle()).disabled(r.state == .sending || !canRemind)
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityHint(canRemind ? tr("a11y_send_value_reminder_to", m.name) : "")
        .onChange(of: r.state) { _, s in
            switch s {
            case .sent: A11y.announce(tr("reminded_value", m.name))
            case .failed: A11y.announce(tr("a11y_could_not_remind_value", m.name))
            case .sending: A11y.announce(tr("sending_progress"))
            case .idle: break
            }
        }
        if !canRemind { Text("your_role_is_view").font(.footnote).foregroundStyle(Brand.inkSecondary) }
        Card { Text("not_confirmed_does_not").foregroundStyle(Brand.ink) }.padding(.top, 4)
        SettingRow(title: tr("view_history"), symbol: "clock") { router.push(.memberHistory(m.id)) }
    }

    private func remindLabel(_ r: Reminder) -> String {
        switch r.state {
        case .idle: tr("remind_reminder")
        case .sending: tr("sending_progress")
        case .sent: tr("reminded_at_value", familyHM(r.at))
        case .failed: tr("could_not_remind_try")
        }
    }
}

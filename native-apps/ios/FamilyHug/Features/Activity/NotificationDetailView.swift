import SwiftUI

/// Call button: opens the system dialer, never claims the call connected.
struct CallButton: View {
    let title: String
    let phone: String
    var danger = false
    @Environment(\.openURL) private var openURL
    /// A call opens the phone app; the app never says it connected and never calls emergency services by itself.
    private var hint: String { L(phone == "115" ? tr("a11y_opens_phone_app_to") : tr("a11y_opens_phone_app_nothing")) }
    var body: some View {
        let label = Label(L(title), systemImage: "phone.fill")
        if danger { Button { if let u = Dialer.url(phone) { openURL(u) } } label: { label }.buttonStyle(DangerButtonStyle()).accessibilityHint(hint) }
        else { Button { if let u = Dialer.url(phone) { openURL(u) } } label: { label }.buttonStyle(PrimaryButtonStyle()).accessibilityHint(hint) }
    }
}

/// "Tôi đã nhận tin": one tap, in place. The label changes only after the server accepted it.
struct AckButton: View {
    let eventId: String
    @Environment(AppEnvironment.self) private var env
    var body: some View {
        let e = env.activity.event(eventId)
        let mine = e?.acks.first { $0.memberId == env.session.userId }
        let busy = env.activity.acking.contains(eventId)
        Button {
            Task { await env.activity.acknowledge(eventId, by: env.session.userId) }
        } label: {
            Label(mine != nil ? tr("you_received_it_at", FHTime.hm(mine!.at)) : (busy ? tr("sending_progress") : (env.activity.ackFailed.contains(eventId) ? tr("not_sent_try_again") : tr("i_got_message"))),
                  systemImage: mine != nil ? "checkmark" : "eye")
        }
        .buttonStyle(SecondaryButtonStyle()).disabled(mine != nil || busy)
        .accessibilityHint(mine == nil ? tr("a11y_tells_family_you_received") : "")
    }
}

/// Remind one person, in place: Nhắc / Đang gửi… / Đã nhắc lúc / Thử lại.
struct RemindButton: View {
    let memberId: String
    var long = false
    var name: String? = nil          // spoken only, so several "Nhắc" buttons on one screen are told apart
    @Environment(AppEnvironment.self) private var env
    var body: some View {
        let st = env.activity.reminder(memberId)
        let text: String = switch st {
        case .idle: long ? tr("remind_reminder") : tr("remind")
        case .sending: tr("sending_progress")
        case .sent(let d): tr("reminded_value", FHTime.hm(d))
        case .failed: long ? tr("could_not_remind_try") : tr("try_again")
        }
        let spoken: String = switch st {
        case .idle: name.map { tr("remind_value", $0) } ?? text
        case .failed: name.map { tr("could_not_remind_value", $0) } ?? text
        case .sent(let d): name.map { tr("reminded_value_at_value", $0, FHTime.hm(d)) } ?? text
        case .sending: text
        }
        Button { Task { await env.activity.remind(memberId, familyId: env.session.familyId) } } label: {
            Label(text, systemImage: { if case .sent = st { return "checkmark" }; return "bell" }())
                .lineLimit(1).minimumScaleFactor(0.8)      // one line: the button never grows taller than its neighbour
        }
        .buttonStyle(SecondaryButtonStyle()).disabled(st == .sending)
        .accessibilityLabel(spoken)
        .accessibilityHint(st == .idle ? tr("a11y_sends_this_person_reminder") : "")
    }
}

/// I02 Notification detail: marks it read and offers the next action for its kind, right here.
struct NotificationDetailView: View {
    let id: String
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router

    var body: some View {
        FHPage(title: tr("notifications")) {
            if let e = env.activity.event(id) { content(e) }
            else { EmptyState(title: tr("notification_not_found"), message: "", symbol: "bell.slash") }
        }
        .task { env.activity.attach(api: env.api); await env.activity.loadIfNeeded(env.session.familyId); env.activity.markRead(id) }
    }

    @ViewBuilder private func content(_ e: ActivityEvent) -> some View {
        let s = env.session
        let d = describe(e, name: env.activity.name(e.memberId, me: s.userId))
        let isMe = e.memberId == s.userId
        let phone = env.activity.phone(e.memberId)
        let name = env.activity.name(e.memberId, me: s.userId)
        Card(tint: e.kind == .sosSent ? Brand.emergency.opacity(0.14) : Brand.sage) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: d.symbol).font(.title).foregroundStyle(d.tone.color).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(d.title).font(.title3.weight(.bold)).foregroundStyle(Brand.ink)
                    Text("\(FHTime.dayLabel(e.at, now: env.activity.serverNow())) · \(FHTime.hm(e.at))").foregroundStyle(Brand.inkSecondary)
                    Text(d.detail).foregroundStyle(Brand.ink).padding(.top, 4)
                }
            }
        }
        .accessibilityElement(children: .combine)
        if e.kind == .sosSent {
            if let phone, !isMe { CallButton(title: tr("call_value", name), phone: phone, danger: true) }
            AckButton(eventId: e.id)
        } else if let phone, !isMe {
            CallButton(title: tr("call_value", name), phone: phone)
            if s.role.canRemind, env.activity.overdueMembers(familyId: s.familyId).contains(where: { $0.member.id == e.memberId }) {
                RemindButton(memberId: e.memberId, long: true, name: name)
            }
        }
        if s.role.seesFamily || isMe {
            SettingRow(title: tr("view_history"), symbol: "clock") { router.push(.memberHistory(e.memberId)) }
                .a11yRow(tr("a11y_view_history_value", name), button: true)
        }
        SettingRow(title: tr("technical_details"), symbol: "info.circle") { router.push(.historyEvent(e.id)) }
            .a11yRow(tr("technical_details"), hint: tr("a11y_server_time_and_event"), button: true)
    }
}

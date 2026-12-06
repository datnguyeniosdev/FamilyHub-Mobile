import SwiftUI

/// J04 Receive SOS. Call and "I got it" are one tap, in place; receipts are explicit.
struct SosIncomingView: View {
    let id: String
    @Environment(AppEnvironment.self) private var env

    var body: some View {
        FHPage(title: tr("need_help")) {
            if let e = env.activity.event(id), e.kind == .sosSent { content(e) }
            else { EmptyState(title: tr("help_request_not_found"), message: "", symbol: "sos") }
        }
        .task { env.activity.attach(api: env.api); await env.activity.loadIfNeeded(env.session.familyId); env.activity.markRead(id) }
    }

    @ViewBuilder private func content(_ e: ActivityEvent) -> some View {
        let me = env.session.userId
        let name = env.activity.name(e.memberId, me: me)
        Card(tint: Brand.emergency.opacity(0.14)) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: "sos").font(.largeTitle).foregroundStyle(Brand.emergency).accessibilityHidden(true)
                Text(tr("value_needs_help", name)).font(.title.weight(.bold)).foregroundStyle(Brand.emergency)
                Text(tr("sent_at_value_server", FHTime.hm(e.at))).font(.body.weight(.bold)).foregroundStyle(Brand.ink)
            }
            .accessibilityElement(children: .ignore)       // urgency is read first, as one sentence
            .accessibilityLabel(ActivityA11y.urgent(name: name))
            .accessibilityValue(tr("sent_at_value_server", FHTime.hm(e.at)))
            .accessibilityAddTraits(.isHeader)
        }
        if e.memberId != me, let p = env.activity.phone(e.memberId) { CallButton(title: tr("call_value", name), phone: p, danger: true) }
        AckButton(eventId: e.id)
        SectionTitle(tr("who_received_it"))
        if e.acks.isEmpty { Card { Text("nobody_has_acknowledged_yet_call").foregroundStyle(Brand.ink) } }
        ForEach(e.acks, id: \.self) { a in
            SettingRow(title: env.activity.name(a.memberId, me: me), subtitle: tr("received_at_value", FHTime.hm(a.at)), symbol: "checkmark.circle").accessibilityElement(children: .combine)
        }
        Card { Text("if_your_relative_is").foregroundStyle(Brand.ink) }
        CallButton(title: tr("call_115"), phone: "115")
    }
    @Environment(\.openURL) private var openURL
}

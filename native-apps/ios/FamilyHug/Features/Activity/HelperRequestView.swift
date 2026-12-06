import SwiftUI

/// J05 A nearby helper opened an SOS alert: who needs help and where, one button to say "I received it".
/// Never claims help is on the way; 115 stays one tap away.
struct HelperRequestView: View {
    let id: String
    @Environment(AppEnvironment.self) private var env
    @Environment(\.openURL) private var openURL

    var body: some View {
        let a = env.activity
        let i = a.helper[id]
        let closed = i.map { $0.state.isClosed } ?? false
        let acked = i?.state == .acknowledged
        FHPage(title: tr("someone_needs_help")) {
            if let i {
                Card {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(i.memberName).font(.title3.weight(.bold)).foregroundStyle(Brand.ink)
                        Text(closed ? (i.state == .cancelled ? tr("request_was_cancelled_no") : tr("request_has_been_handled")) : tr("needs_help")).foregroundStyle(Brand.ink)
                        if let loc = i.locationLabel, !loc.isEmpty {
                            Text("address_family_entered").font(.subheadline).foregroundStyle(Brand.inkSecondary).padding(.top, 10)
                            Text(loc).font(.body).foregroundStyle(Brand.ink)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
                if !closed {
                    Button { Task { await a.acknowledgeHelper(id) } } label: {
                        Label(acked ? tr("confirmed") : (a.helperBusy ? tr("sending_progress") : tr("i_got_message")), systemImage: acked ? "checkmark" : "eye")
                    }
                    .buttonStyle(PrimaryButtonStyle()).disabled(acked || a.helperBusy)
                    .accessibilityHint(acked ? "" : tr("a11y_tells_family_you_received_it"))
                }
                if acked { Text("family_knows_someone_received").font(.subheadline).foregroundStyle(Brand.inkSecondary) }
                if a.helperFailed { Text("could_not_send_confirmation").foregroundStyle(Brand.emergency) }
            } else {
                EmptyState(title: tr("this_request_is_no"), message: tr("it_may_have_been"), symbol: "questionmark.circle")
            }
            SectionTitle(tr("if_you_see_danger"))
            CallButton(title: tr("call_115"), phone: "115", danger: true)
            Text("family_hug_is_not")
                .font(.subheadline).foregroundStyle(Brand.inkSecondary)
        }
        .task { await a.loadHelper(id) }   // GET /emergency/requests/{id}/helper-info
    }
}

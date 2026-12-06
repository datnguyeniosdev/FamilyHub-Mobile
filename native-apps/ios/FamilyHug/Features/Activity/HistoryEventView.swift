import SwiftUI

/// K03 Event detail for audit: server time, id, receipts.
struct HistoryEventView: View {
    let id: String
    @Environment(AppEnvironment.self) private var env

    var body: some View {
        FHPage(title: tr("event_details")) {
            if let e = env.activity.event(id) {
                let me = env.session.userId
                let d = describe(e, name: env.activity.name(e.memberId, me: me))
                SettingRow(title: d.title, subtitle: d.detail, symbol: d.symbol).accessibilityElement(children: .combine)
                SettingRow(title: tr("server_time"), subtitle: "\(FHTime.dmy(e.at)) \(FHTime.hm(e.at))", symbol: "clock").accessibilityElement(children: .combine)
                SettingRow(title: tr("event_id"), subtitle: e.id, symbol: "info.circle").accessibilityElement(children: .combine)
                if e.kind == .sosSent {
                    SectionTitle(tr("received_by"))
                    if e.acks.isEmpty { Card { Text("nobody_has_acknowledged_yet").foregroundStyle(Brand.ink) } }
                    ForEach(e.acks, id: \.self) { a in
                        SettingRow(title: env.activity.name(a.memberId, me: me), subtitle: tr("received_at_value", FHTime.hm(a.at)), symbol: "checkmark.circle").accessibilityElement(children: .combine)
                    }
                }
                Card { Text("time_is_recorded_by").foregroundStyle(Brand.ink) }
            } else {
                EmptyState(title: tr("event_not_found"), message: "", symbol: "questionmark.circle")
            }
        }
        .loadsActivity()
    }
}

import SwiftUI

/// I03 Overdue alert: who is late, with one-tap call and one-tap remind.
struct OverdueView: View {
    @Environment(AppEnvironment.self) private var env

    var body: some View {
        let late = env.activity.overdueMembers(familyId: env.session.familyId)
        FHPage(title: tr("overdue_alerts")) {
            if late.isEmpty {
                EmptyState(title: tr("nobody_is_overdue"), message: tr("everyone_confirmed_or_is"), symbol: "checkmark.circle")
            } else {
                Card { Text("not_confirmed_does_not").foregroundStyle(Brand.ink) }
                ForEach(late, id: \.member.id) { m, e in
                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack(spacing: 12) {
                                    AvatarView(name: m.name, size: 48)
                                    VStack(alignment: .leading) {
                                        Text(m.name).font(.headline).foregroundStyle(Brand.ink)
                                        Text(tr("overdue_since_value", FHTime.hm(e.at))).font(.subheadline).foregroundStyle(Brand.inkSecondary)
                                    }
                                }
                                Label("overdue", systemImage: "exclamationmark.triangle").font(.subheadline.weight(.semibold)).foregroundStyle(Tone.late.color)
                            }
                            .accessibilityElement(children: .combine)
                            // Side by side when both fit on one line; otherwise stacked, each full width. Never two-line labels.
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 12) {
                                    CallButton(title: tr("call"), phone: m.phone).frame(minWidth: 150).accessibilityLabel(tr("call_value", m.name))
                                    if env.session.role.canRemind { RemindButton(memberId: m.id, name: m.name).frame(minWidth: 190) }
                                }
                                VStack(spacing: 10) {
                                    CallButton(title: tr("call"), phone: m.phone).accessibilityLabel(tr("call_value", m.name))
                                    if env.session.role.canRemind { RemindButton(memberId: m.id, name: m.name) }
                                }
                            }
                        }
                    }
                }
            }
        }
        .loadsActivity()
    }
}

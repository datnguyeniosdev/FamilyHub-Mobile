import SwiftUI

/// K02 One member's history, with confirmed / overdue counts.
struct MemberHistoryView: View {
    let id: String
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router

    var body: some View {
        let s = env.session
        let name = env.activity.name(id, me: s.userId)
        let mine = env.activity.visible(familyId: s.familyId, userId: s.userId, role: s.role).filter { $0.memberId == id }
        let ok = mine.filter { $0.kind == .confirmed }.count, late = mine.filter { $0.kind == .overdue }.count
        FHPage(title: tr("history_value", name)) {
            EventList(events: mine, emptyTitle: tr("no_activity_yet_for", name), onTap: { router.push(.historyEvent($0.id)) }) {
                HStack(spacing: 8) {
                    Label(tr("value_confirmations", ok), systemImage: "checkmark.circle").foregroundStyle(Tone.ok.color)
                    Label(tr("value_overdue", late), systemImage: "exclamationmark.triangle").foregroundStyle((late > 0 ? Tone.late : Tone.mute).color)
                }
                .font(.subheadline.weight(.semibold))
                .accessibilityElement(children: .ignore).accessibilityLabel(ActivityA11y.counts(confirmed: ok, late: late))
            }
        }
        .loadsActivity()
    }
}

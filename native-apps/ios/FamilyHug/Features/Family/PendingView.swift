import SwiftUI

/// D03 The list behind one part of the status line: overdue (most overdue first), waiting, or done.
struct PendingView: View {
    enum Filter: String, CaseIterable { case overdue, pending, done }
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @State private var f: Filter

    init(filter: String?) { _f = State(initialValue: Filter(rawValue: filter ?? "") ?? .overdue) }

    var body: some View {
        let o = env.family.overview(env.session.familyId)
        Page(title: title) {
            Picker("filter", selection: $f) {
                Text(verbatim: tr("overdue_value", o.overdue)).tag(Filter.overdue)
                Text(verbatim: tr("waiting_value", o.pending)).tag(Filter.pending)
                Text(verbatim: tr("done_value", o.confirmed)).tag(Filter.done)
            }
            .pickerStyle(.segmented).padding(.bottom, 6)
            // The segmented control speaks its selection; the list below changes, so say how many are shown now.
            .onChange(of: f) { _, _ in
                let n = rows(env.family.overview(env.session.familyId)).count
                A11y.announce(tr("a11y_value_people", title, n))
            }
            let list = rows(o)
            if list.isEmpty {
                Card { Text(L(empty)).foregroundStyle(Brand.ink) }
            } else {
                ForEach(list) { m in
                    if f == .overdue { FamilyOverdueRow(m: m) { router.push(.memberStatus(m.id)) } }
                    else { FamilyMemberRow(m: m) { router.push(.memberStatus(m.id)) } }
                }
            }
        }
        .task { env.family.attach(api: env.api); await env.family.loadIfNeeded(env.session.familyId) }
    }

    private func rows(_ o: FamilyOverview) -> [DashMember] {
        switch f {
        case .overdue: o.overdueSorted
        case .pending: o.members.filter { $0.status == .pending }
        case .done: o.members.filter { $0.status == .confirmed }
        }
    }
    private var title: String { switch f { case .overdue: tr("overdue"); case .pending: tr("waiting_to_confirm"); case .done: tr("completed") } }
    private var empty: String { switch f { case .overdue: tr("nobody_is_overdue"); case .pending: tr("nothing_is_waiting"); case .done: tr("no_one_has_confirmed") } }
}

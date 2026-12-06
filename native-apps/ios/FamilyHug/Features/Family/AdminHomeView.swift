import SwiftUI

/// D01 Overview. One glanceable screen: how many are done, waiting and overdue, the most overdue first.
/// Wide screens show the person's detail beside the overview instead of pushing a screen.
struct AdminHomeView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @State private var picked: String?

    var body: some View {
        GeometryReader { geo in
            let split = geo.size.width >= 700
            let o = env.family.overview(env.session.familyId)
            HStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) { header(o); dashboard(o, split: split) }
                        .padding(20).frame(maxWidth: split ? .infinity : 680).frame(maxWidth: .infinity)
                }
                .frame(width: split ? 380 : nil)
                if split {
                    Divider()
                    if let picked { MemberStatusView(id: picked, embedded: true).id(picked) }
                    else { EmptyState(title: tr("choose_person"), message: tr("detail_shows_here"), symbol: "person.2").frame(maxHeight: .infinity) }
                }
            }
        }
        .background(Brand.page)
        .toolbar(.hidden, for: .navigationBar)
        .task(id: env.session.familyId) { env.family.attach(api: env.api); await env.family.load(env.session.familyId) }
        .refreshable { await env.family.load(env.session.familyId) }
        .onChange(of: env.family.overview(env.session.familyId).updatedAt) { _, _ in publishWidgets() }
        .onAppear { publishWidgets() }
        // Wide layout: the detail pane changes without a push, so say who is shown now.
        .onChange(of: picked) { _, id in
            if let id, let m = env.family.overview(env.session.familyId).member(id) { A11y.announce(tr("a11y_now_viewing_value", m.name)) }
        }
    }

    /// W02 overview and W05 call: the same numbers the dashboard shows, with the time they were written.
    private func publishWidgets() {
        // Only server numbers: with nothing loaded yet the widget is cleared (it then says "no data"), never filled with zeros.
        guard env.family.hasData else { WidgetPublisher.clearFamily(); return }
        let o = env.family.overview(env.session.familyId)
        let c = env.settings.primary   // the person's own first saved number
        WidgetPublisher.publishFamily(at: o.updatedAt, name: o.name, confirmed: o.confirmed, pending: o.pending, overdue: o.overdue,
                                      nextTime: nil, nextQuestion: nil, callName: c?.name, callPhone: c?.phone,
                                      overdueList: o.overdueSorted.map { OverdueItem(name: $0.name, minutes: $0.overdueMinutes) },
                                      schedules: NextSchedules.upcoming(env.schedules.items.filter { env.schedules.isLive || $0.familyId == env.session.familyId }, now: Date()))
    }

    private func header(_ o: FamilyOverview) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            // One row: family name (one line, shrinks before it wraps) with its chevron, and the two round buttons, all
            // centred on the same line. The role and update time sit underneath, aligned to the title.
            HStack(spacing: 12) {
                Button { router.push(.familySwitch) } label: {
                    HStack(spacing: 6) {
                        Text(o.name).font(.title.weight(.bold)).foregroundStyle(Brand.ink)
                            .multilineTextAlignment(.leading)   // wraps instead of clipping at large text sizes
                        Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Brand.inkSecondary)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 48).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityHint(tr("switch_family")).accessibilityAddTraits(.isHeader)
                HeaderActions()
            }
            Text(verbatim: tr("value_today_updated_at", L(env.session.role.title), familyHM(o.updatedAt)))
                .font(.subheadline).foregroundStyle(Brand.inkSecondary)
            SrvStateBanner(state: env.family.loadState, note: env.family.liveOverview == nil ? nil : tr("showing_data_from_value", familyHM(o.updatedAt))) {
                Task { await env.family.load(env.session.familyId) }
            }
        }
    }

    @ViewBuilder private func dashboard(_ o: FamilyOverview, split: Bool) -> some View {
        let late = o.overdueSorted
        let open: (DashMember) -> Void = { m in if split { picked = m.id } else { router.push(.memberStatus(m.id)) } }
        if o.members.isEmpty {
            Card { Text("no_members_yet_invite") }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: "\(o.confirmed)").font(.system(.largeTitle).weight(.bold)).foregroundStyle(Brand.ink)
                Text(verbatim: tr("value_done", o.total)).font(.title3).foregroundStyle(Brand.ink)
            }
            // One sentence: "2 of 5 done, 1 waiting, 2 overdue". The bar and its labels are hidden (FamilyStatusBar).
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(FamilyA11y.summary(done: o.confirmed, waiting: o.pending, overdue: o.overdue, total: o.total))
            FamilyStatusBar(done: o.confirmed, waiting: o.pending, overdue: o.overdue)
            if late.isEmpty {
                Card { Label("nobody_is_overdue", systemImage: "checkmark.circle").foregroundStyle(Brand.ink) }.padding(.top, 8)
            } else {
                SectionTitle(tr("overdue_longest_first"))
                ForEach(late.prefix(3)) { m in FamilyOverdueRow(m: m, selected: split && picked == m.id) { open(m) } }
                if late.count > 3 {
                    Button(tr("value_more", late.count - 3)) { router.push(.pending("overdue")) }.frame(minHeight: 48)
                        .accessibilityHint(tr("a11y_opens_list_overdue_people"))
                }
            }
            SectionTitle(tr("recent_activity"))
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(o.confirmedSorted.prefix(3)) { m in
                        Label(tr("value_confirmed_at_value", m.name, m.timeLabel), systemImage: "checkmark.circle")
                            .font(.subheadline).foregroundStyle(Brand.ink)
                    }
                    if o.confirmed == 0 { Text("no_one_has_confirmed_today").font(.subheadline).foregroundStyle(Brand.inkSecondary) }
                }
            }
            SectionTitle(tr("everyone"))
            ForEach(o.members) { m in FamilyMemberRow(m: m) { open(m) } }
        }
    }
}

import SwiftUI

/// I01 Inbox: filters, mark all read, overdue alert row.
struct InboxView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @State private var filter = ActivityFilter.all

    var body: some View {
        let s = env.session
        let all = env.activity.visible(familyId: s.familyId, userId: s.userId, role: s.role)
        let late = s.role.seesFamily ? env.activity.overdueMembers(familyId: s.familyId).count : 0
        FHPage(title: tr("notifications")) {
            EventList(events: all.filter(filter.matches), onTap: { router.push(.notification($0.id)) }) {
                notificationRows
                if late > 0 {
                    let lateTitle = tr("inbox_value_overdue", late)
                    SettingRow(title: lateTitle, subtitle: tr("call_or_remind_now"), symbol: "exclamationmark.triangle") { router.push(.overdue) }
                        .a11yRow(lateTitle, value: tr("call_or_remind_now"), hint: tr("a11y_opens_list_overdue_people"), button: true)
                }
                FilterChips(selection: $filter)
            }
        }
        .loadsActivity(refresh: true)
        .task(id: env.session.familyId) { env.activity.attach(api: env.api); await env.activity.loadNotifications() }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("mark_all_read") { env.activity.markAllRead(familyId: s.familyId, userId: s.userId, role: s.role) }
                    .frame(minHeight: 44)
            }
        }
    }

    /// Server inbox (live only). Tap marks one read on the server; the dot goes after it accepted.
    @ViewBuilder private var notificationRows: some View {
        let a = env.activity
        if a.isLive {
            SrvStateBanner(state: a.notificationsState) { Task { await a.loadNotifications() } }
            ForEach(a.notifications) { n in
                SettingRow(title: n.title, subtitle: FHTime.hm(n.createdAt), symbol: n.symbol, onTap: { Task { await a.markNotificationRead(n.id) } }) {
                    if !n.read { Circle().fill(Brand.emergency).frame(width: 12, height: 12) }
                }
                .a11yRow(tr("%@, %@", n.title, FHTime.hm(n.createdAt)), value: n.read ? "" : tr("unread"), hint: tr("a11y_marks_it_as_read"), button: true)
            }
        }
    }
}

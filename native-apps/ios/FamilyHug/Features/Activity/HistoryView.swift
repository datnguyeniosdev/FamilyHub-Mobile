import SwiftUI

/// Shared look for the three in-place action buttons on SOS screens.
struct DangerButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline)
            .foregroundStyle(Color(light: 0xFFFFFF, dark: 0x410002))
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Brand.emergency.opacity(enabled ? 1 : 0.5), in: Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// Attaches the live client and loads the feed for the selected family (no-op in demo mode). `refresh` reloads on every
/// appearance (list roots); detail screens only load when nothing is cached yet.
private struct ActivityLoader: ViewModifier {
    @Environment(AppEnvironment.self) private var env
    let refresh: Bool
    func body(content: Content) -> some View {
        content.task(id: env.session.familyId) {
            env.activity.attach(api: env.api)
            if refresh { await env.activity.load(env.session.familyId) } else { await env.activity.loadIfNeeded(env.session.familyId) }
        }
    }
}
extension View {
    func loadsActivity(refresh: Bool = false) -> some View { modifier(ActivityLoader(refresh: refresh)) }
}

/// Filter chips for Inbox / History.
struct FilterChips: View {
    @Binding var selection: ActivityFilter
    var body: some View {
        HStack(spacing: 8) {
            ForEach(ActivityFilter.allCases) { f in
                Button { selection = f } label: {
                    Text(L(f.title)).font(.subheadline.weight(.semibold)).padding(.horizontal, 16).frame(minHeight: 44)
                        .foregroundStyle(selection == f ? Brand.onPrimary : Brand.ink)
                        .background(selection == f ? Brand.primary : Brand.sage, in: Capsule())
                }
                .buttonStyle(.plain).accessibilityAddTraits(selection == f ? .isSelected : [])
                .accessibilityHint(tr("a11y_filters_list"))
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .contain).accessibilityLabel(tr("a11y_filters"))
    }
}

/// Grouped by day, newest first; unread ones carry a red dot.
struct EventList<Header: View>: View {
    let events: [ActivityEvent]
    var emptyTitle = "no_activity_yet"   // a key, translated by EmptyState
    var onTap: (ActivityEvent) -> Void
    @ViewBuilder var header: Header
    @Environment(AppEnvironment.self) private var env

    var body: some View {
        let now = env.activity.serverNow()
        SrvStateBanner(state: env.activity.loadState) { Task { await env.activity.load(env.session.familyId) } }
        SrvStateBanner(state: env.activity.actionState)
        header
        if events.isEmpty, env.activity.loadState == .idle || env.activity.loadState == .ready {
            EmptyState(title: emptyTitle, message: tr("when_someone_confirms_or"), symbol: "bell")
        }
        ForEach(Array(events.enumerated()), id: \.element.id) { i, e in
            let label = FHTime.dayLabel(e.at, now: now)
            if i == 0 || label != FHTime.dayLabel(events[i - 1].at, now: now) { SectionTitle(label) }
            let d = describe(e, name: env.activity.name(e.memberId, me: env.session.userId))
            let spoken = ActivityA11y.eventRow(title: d.title, day: label, time: FHTime.hm(e.at), unread: !e.read)
            SettingRow(title: d.title, subtitle: FHTime.hm(e.at), symbol: d.symbol, onTap: { onTap(e) }) {
                if e.read { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Brand.inkSecondary) }
                else { Circle().fill(Brand.emergency).frame(width: 12, height: 12) }   // the row speaks "chưa đọc"
            }
            .a11yRow(spoken.label, value: spoken.value, hint: tr("a11y_opens_details"), button: true)
        }
    }
}

/// K01 History (tab root for members): server times only, with filters.
struct HistoryView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @State private var filter = ActivityFilter.all

    var body: some View {
        let all = env.activity.visible(familyId: env.session.familyId, userId: env.session.userId, role: env.session.role)
        FHPage(title: tr("history")) {
            EventList(events: all.filter(filter.matches), onTap: { router.push(.historyEvent($0.id)) }) {
                FilterChips(selection: $filter)
            }
        }
        .loadsActivity(refresh: true)
    }
}

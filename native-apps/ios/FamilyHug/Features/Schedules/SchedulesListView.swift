import SwiftUI

/// H01 Routines tab root. Filter all / running / paused; pause and resume are one tap, in place.
/// Wide (by available width): list and detail side by side, no Back in the detail pane.
struct SchedulesListView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @Environment(\.uiStyle) private var style

    var body: some View {
        GeometryReader { geo in
            let split = geo.size.width >= 700
            Group {
                if split {
                    HStack(spacing: 0) {
                        list(split: true).frame(width: 360)
                        Divider()
                        detailPane
                    }
                } else {
                    list(split: false)
                }
            }
            .overlay(alignment: .bottom) { noticeBanner }
            .overlay(alignment: .bottomTrailing) { createButton(split: split) }
        }
        .background(Brand.page)
        .navigationTitle("check_in_routines").navigationBarTitleDisplayMode(.inline)
        .task(id: env.session.familyId) { env.schedules.attach(api: env.api); await env.schedules.load(env.session.familyId) }
    }

    private var store: SchedulesStore { env.schedules }
    private var canManage: Bool { env.session.role.canManageSchedules }

    @ViewBuilder private func list(split: Bool) -> some View {
        @Bindable var store = env.schedules
        let all = store.schedules(familyId: env.session.familyId)
        let shown = store.filtered(familyId: env.session.familyId)
        ScrollView {
            SrvStateBanner(state: store.loadState) { Task { await store.load(env.session.familyId) } }
                .padding(.horizontal, 20).padding(.top, 8).frame(maxWidth: 680).frame(maxWidth: .infinity)
            if all.isEmpty {
                if store.loadState == .idle || store.loadState == .ready {
                    EmptyState(title: tr("no_routines_yet"), message: tr("create_routine_to_remind"), symbol: "calendar")
                }
            } else {
                VStack(spacing: 10) {
                    Picker("filter", selection: $store.filter) {
                        ForEach(ScheduleFilter.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented).padding(.bottom, 2)
                    // The segmented control speaks its selection; the list under it changes, so say how many are shown.
                    .onChange(of: store.filter) { _, f in
                        A11y.announce(tr("a11y_value_routines", f.title, store.filtered(familyId: env.session.familyId).count))
                    }
                    if shown.isEmpty {
                        EmptyState(title: tr("no_routines_here"), message: tr("change_filter_to_see"), symbol: "calendar")
                    }
                    ForEach(shown) { s in row(s, selected: split && store.selectedId == s.id, split: split) }
                }
                .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 96)
                .frame(maxWidth: 680).frame(maxWidth: .infinity)
            }
        }
    }

    private func row(_ s: Schedule, selected: Bool, split: Bool) -> some View {
        let pause = s.pauseLabel(store.now())
        return HStack(spacing: 8) {
            Button {
                if split { store.selectedId = s.id } else { router.push(.schedule(s.id)) }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: s.kind.symbol).font(.title3).foregroundStyle(Brand.primary).frame(width: 40, height: 40)
                        .background(Brand.sage, in: RoundedRectangle(cornerRadius: 12, style: .continuous)).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: "\(s.timeLabel) · \(s.question)").font(.body.weight(.semibold)).foregroundStyle(Brand.ink)
                            .multilineTextAlignment(.leading)
                        Text("\(store.names(s.memberIds)) · \(s.daysLabel)" + (pause.map { " · \($0)" } ?? ""))
                            .font(.subheadline).foregroundStyle(Brand.inkSecondary).multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, minHeight: style == .senior ? 88 : 60, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(tr("a11y_opens_routine_details"))
            .accessibilityAddTraits(selected ? .isSelected : [])
            Toggle(tr("turn_on_routine_value", s.timeLabel, s.question), isOn: Binding(get: { s.active }, set: { store.setActive(s.id, $0) }))
                .labelsHidden().tint(Brand.primary).disabled(!canManage || store.busy.contains(s.id)).frame(minWidth: 52, minHeight: style.minTouch)
        }
        .padding(.horizontal, 16)
        .background(selected ? Brand.sage : Brand.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(selected ? Brand.primary : Brand.ink.opacity(0.08)))
        .opacity(s.active ? 1 : 0.6)
    }

    @ViewBuilder private var detailPane: some View {
        if let id = store.selectedId, store.byId(id) != nil {
            ScheduleDetailView(id: id, embedded: true).id(id)
        } else {
            EmptyState(title: tr("choose_routine"), message: tr("routine_details_appear_here"), symbol: "calendar")
                .frame(maxHeight: .infinity)
        }
    }

    @ViewBuilder private func createButton(split: Bool) -> some View {
        if canManage {
            Button { router.push(.scheduleEditor(nil)) } label: {
                Label("new_routine", systemImage: "plus").font(.headline).foregroundStyle(Brand.onPrimary)
                    .padding(.horizontal, 20).frame(minHeight: max(52, style.minTouch))
                    .background(Brand.primary, in: Capsule())
            }
            .padding(20)
            .shadow(color: .black.opacity(0.15), radius: 6, y: 3)
        }
    }

    @ViewBuilder private var noticeBanner: some View {
        if let n = store.notice {
            Group {
                if let undo = n.undo { UndoBanner(text: n.text) { store.restore(undo) } }
                else {
                    Text(n.text).foregroundStyle(.white).padding(.horizontal, 16).frame(minHeight: 48)
                        .background(Brand.ink, in: Capsule()).padding(16)
                }
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .task(id: n.id) {
                try? await Task.sleep(for: .seconds(5))
                if store.notice?.id == n.id { withAnimation { store.notice = nil } }
            }
            .padding(.bottom, canManage ? 72 : 0)
        }
    }
}

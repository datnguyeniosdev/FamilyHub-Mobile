import SwiftUI

/// H06 Detail: pause / resume / skip in place, edit, delete with confirm + undo. `embedded` = right pane, no Back.
struct ScheduleDetailView: View {
    let id: String
    var embedded = false
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @Environment(\.uiStyle) private var style
    @State private var confirmDelete = false
    @State private var pickRange = false

    private var store: SchedulesStore { env.schedules }
    private var canManage: Bool { env.session.role.canManageSchedules }

    var body: some View {
        content
            .background(Brand.page)
            .navigationTitle(embedded ? "" : tr("routine_details")).navigationBarTitleDisplayMode(.inline)
            .onAppear {
                // Right pane of the wide layout: no push happens, so say what it shows now. A pushed screen is a new screen.
                if embedded, let s = store.byId(id) { A11y.announce(tr("a11y_routine_details_value", s.timeLabel, s.question)) }
                else if !embedded { A11y.screenChanged() }
            }
            .task { env.schedules.attach(api: env.api); await env.schedules.loadIfNeeded(env.session.familyId) }
    }

    @ViewBuilder private var content: some View {
        if let s = store.byId(id) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if embedded { Text("routine_details").font(.title2.weight(.bold)).foregroundStyle(Brand.ink).accessibilityAddTraits(.isHeader) }
                    Card(tint: Brand.sage) {
                        HStack(spacing: 14) {
                            Image(systemName: s.kind.symbol).font(.title).foregroundStyle(Brand.primary).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L(s.question)).font(.title3.weight(.bold)).foregroundStyle(Brand.ink).a11yHeading()
                                Text(verbatim: "\(s.timeLabel) · \(s.daysLabel)").foregroundStyle(Brand.inkSecondary)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                    SettingRow(title: tr("recipients"), subtitle: store.names(s.memberIds), symbol: "person.2")
                    SettingRow(title: tr("repeat_reminder"), subtitle: ReminderRules.repeatText(s.rules.repeatEveryMin), symbol: "repeat")
                    SettingRow(title: tr("overdue_after"), subtitle: ReminderRules.overdueText(s.rules.overdueAfterMin) + (s.rules.notifyAdmins ? " · " + tr("notifies_admin") : ""), symbol: "clock")
                    if canManage { manage(s) } else {
                        Text("you_can_only_view_this").foregroundStyle(Brand.inkSecondary).padding(.top, 8)
                    }
                }
                .padding(20).frame(maxWidth: 680).frame(maxWidth: .infinity)
            }
        } else {
            EmptyState(title: tr("routine_not_found"), message: tr("this_routine_was_deleted"), symbol: "calendar").frame(maxHeight: .infinity)
        }
    }

    @ViewBuilder private func manage(_ s: Schedule) -> some View {
        Card {
            Toggle(isOn: Binding(get: { s.active }, set: { store.setActive(s.id, $0) })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("active").font(.body.weight(.semibold)).foregroundStyle(Brand.ink)
                    if !s.active { Text("paused_no_reminders_never").font(.subheadline).foregroundStyle(Brand.inkSecondary) }
                }
            }
            .tint(Brand.primary).frame(minHeight: style.minTouch).disabled(store.busy.contains(s.id))
        }
        pauseSection(s)
        Button { router.push(.scheduleEditor(s.id)) } label: { Label("edit", systemImage: "pencil") }
            .buttonStyle(SecondaryButtonStyle()).padding(.top, 4)
        Button(role: .destructive) { confirmDelete = true } label: {
            Label("delete_routine", systemImage: "trash").font(.body.weight(.semibold)).foregroundStyle(Brand.emergency)
                .frame(maxWidth: .infinity, minHeight: style.minTouch + 8)
                .background(Brand.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Brand.ink.opacity(0.08)))
        }
        .confirmationDialog("delete_this_routine", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("delete_routine", role: .destructive) {
                // Demo: Undo shows on the list. Live: deleted on the server first; on failure we stay here and say so.
                Task { if await store.delete(s.id), !embedded { router.pop() } }
            }
            Button("keep", role: .cancel) {}
        } message: { Text("you_can_undo_right_after") }
    }

    /// Pause today, a week, a range, skip the next one, or resume. One tap, result shows in place.
    private func pauseSection(_ s: Schedule) -> some View {
        let now = store.now()
        let label = s.pauseLabel(now)
        return Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("pause").font(.headline).foregroundStyle(Brand.ink).a11yHeading()
                if let label {
                    Text(L(label)).foregroundStyle(Brand.inkSecondary).accessibilityAddTraits(.updatesFrequently)
                    Button { store.setActive(s.id, true) } label: { Label("resume_routine", systemImage: "repeat") }
                        .buttonStyle(SecondaryButtonStyle()).disabled(store.busy.contains(s.id))
                } else {
                    ScheduleFlow {
                        ScheduleChip(title: tr("today")) { store.pauseDays(s.id, 1) }
                        ScheduleChip(title: tr("7_days")) { store.pauseDays(s.id, 7) }
                        ScheduleChip(title: tr("this_weekend")) { let (a, b) = ScheduleRules.weekend(now); store.pauseRange(s.id, from: a, to: b) }
                        ScheduleChip(title: tr("summer_break")) { let (a, b) = ScheduleRules.summerBreak(now); store.pauseRange(s.id, from: a, to: b) }
                        ScheduleChip(title: tr("pick_dates")) { pickRange = true }
                        ScheduleChip(title: tr("skip_next")) { store.skipNext(s.id) }
                    }
                }
            }
        }
        .sheet(isPresented: $pickRange) { RangeSheet(now: now) { a, b in store.pauseRange(s.id, from: a, to: b) } }
    }
}

private struct RangeSheet: View {
    let now: Date
    let onDone: (Date, Date) -> Void
    @State private var from: Date
    @State private var to: Date
    @Environment(\.dismiss) private var dismiss

    init(now: Date, onDone: @escaping (Date, Date) -> Void) {
        self.now = now; self.onDone = onDone
        _from = State(initialValue: now); _to = State(initialValue: now)
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("from", selection: $from, in: Calendar.current.startOfDay(for: now)..., displayedComponents: .date)
                DatePicker("to", selection: $to, in: from..., displayedComponents: .date)
            }
            .navigationTitle("choose_dates").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("pause") { onDone(from, to); dismiss() } }
            }
            .onChange(of: from) { if to < from { to = from } }
            .onAppear { A11y.screenChanged() }
        }
        .presentationDetents([.medium])
    }
}

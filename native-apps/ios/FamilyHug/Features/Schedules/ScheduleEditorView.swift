import SwiftUI

/// Wrapping row for chips (7 weekdays wrap onto more lines at large text sizes).
struct ScheduleFlow: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(proposal.width ?? .infinity, subviews).size
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (v, p) in zip(subviews, arrange(bounds.width, subviews).points) {
            v.place(at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y), proposal: .unspecified)
        }
    }
    private func arrange(_ width: CGFloat, _ subviews: Subviews) -> (size: CGSize, points: [CGPoint]) {
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, maxX: CGFloat = 0
        var pts: [CGPoint] = []
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0 && x + s.width > width { x = 0; y += rowH + spacing; rowH = 0 }
            pts.append(CGPoint(x: x, y: y))
            x += s.width + spacing; rowH = max(rowH, s.height); maxX = max(maxX, x - spacing)
        }
        return (CGSize(width: maxX, height: y + rowH), pts)
    }
}

/// A pill button. `choice` makes it a selectable option: VoiceOver gets the selected trait, a hint, and hears the new
/// state after a tap. `spoken` replaces the label for VoiceOver (a weekday "T2" is read "Thứ Hai").
struct ScheduleChip: View {
    enum Choice { case none, single, multi }
    let title: String
    var symbol: String? = nil
    var selected = false
    var avatar: String? = nil
    var choice = Choice.none
    var spoken: String? = nil
    let action: () -> Void
    @Environment(\.uiStyle) private var style
    var body: some View {
        Button {
            action()
            switch choice {
            case .multi: A11y.announce(selected ? tr("a11y_value_not_selected", spoken ?? L(title)) : tr("a11y_value_selected", spoken ?? L(title)))
            case .single: if !selected { A11y.announce(tr("a11y_value_selected", spoken ?? L(title))) }
            case .none: break
            }
        } label: {
            HStack(spacing: 6) {
                if let avatar { AvatarView(name: avatar, size: 24) }
                else if let symbol { Image(systemName: symbol).accessibilityHidden(true) }
                Text(L(title))
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(selected ? Brand.onPrimary : Brand.primary)
            .padding(.horizontal, 14).frame(minHeight: style.minTouch)
            .background(selected ? Brand.primary : Brand.primary.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(spoken ?? L(title))
        .accessibilityHint(choice == .multi ? tr("a11y_tap_to_select_or") : choice == .single ? tr("a11y_tap_to_select") : "")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// H02 Routine editor: one screen. Recipients, kind, time, repeat, preview, Advanced sheet, sticky Save, Cancel with guard.
struct ScheduleEditorView: View {
    let id: String?
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @Environment(\.uiStyle) private var style
    @State private var draft = ScheduleDraft()
    @State private var initial = ScheduleDraft()
    @State private var loaded = false
    @State private var missing = false
    @State private var discard = false
    @State private var advanced = false
    @State private var customTime = false
    private static let quick = [360, 480, 720, 1080, 1260]

    private var dirty: Bool { !draft.sameAs(initial) }

    var body: some View {
        Group {
            if !env.session.role.canManageSchedules {
                EmptyState(title: tr("no_permission"), message: tr("you_can_only_view"), symbol: "lock").frame(maxHeight: .infinity)
            } else if missing {
                EmptyState(title: tr("routine_not_found"), message: tr("this_routine_was_deleted"), symbol: "calendar").frame(maxHeight: .infinity)
            } else { form }
        }
        .background(Brand.page)
        .navigationTitle(draft.editingId.isEmpty ? tr("new_routine") : tr("edit_routine")).navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("cancel") { if dirty { discard = true } else { dismiss() } }.frame(minHeight: style.minTouch)
            }
        }
        .confirmationDialog("discard_changes", isPresented: $discard, titleVisibility: .visible) {
            Button("discard", role: .destructive) { dismiss() }
            Button("keep_editing", role: .cancel) {}
        } message: { Text("unsaved_changes_will_be") }
        .onAppear { A11y.screenChanged() }
        .task {
            guard !loaded else { return }
            loaded = true
            env.schedules.attach(api: env.api); env.schedules.saveError = nil
            await env.schedules.loadIfNeeded(env.session.familyId)
            if let id {
                guard let s = env.schedules.byId(id) else { missing = true; return }
                draft = ScheduleDraft(s)
            }
            initial = draft
        }
    }

    private var members: [RosterEntry] { env.schedules.choices(familyId: env.session.familyId) }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(tr("recipients"))
                ScheduleFlow {
                    ForEach(members) { m in
                        ScheduleChip(title: m.name, selected: draft.memberIds.contains(m.id), avatar: m.name, choice: .multi) { draft.toggleMember(m.id) }
                    }
                }
                SectionTitle(tr("check_in_type"))
                ScheduleFlow {
                    ForEach(CheckKind.allCases) { k in
                        ScheduleChip(title: k.title, symbol: k.symbol, selected: draft.kind == k, choice: .single) { draft.kind = k }
                    }
                }
                if draft.kind == .custom {
                    TextField("question_placeholder", text: $draft.customQuestion)
                        .padding(14).frame(minHeight: style.minTouch)
                        .background(Brand.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Brand.ink.opacity(0.12)))
                        .accessibilityLabel(tr("a11y_question_required"))
                        .accessibilityHint(tr("a11y_up_to_60_characters"))
                        .onChange(of: draft.customQuestion) { _, v in if v.count > 60 { draft.customQuestion = String(v.prefix(60)) } }
                }
                SectionTitle(tr("time"))
                ScheduleFlow {
                    ForEach(Self.quick, id: \.self) { q in
                        ScheduleChip(title: ScheduleRules.hm(q), selected: draft.minutes == q, choice: .single) { draft.minutes = q }
                    }
                    ScheduleChip(title: Self.quick.contains(draft.minutes) ? tr("other_time") : ScheduleRules.hm(draft.minutes),
                                 symbol: "clock", selected: !Self.quick.contains(draft.minutes),
                                 spoken: Self.quick.contains(draft.minutes) ? tr("a11y_choose_another_time") : tr("a11y_time_value_tap_to", ScheduleRules.hm(draft.minutes))) { customTime = true }
                }
                SectionTitle(tr("repeat"))
                ScheduleFlow {
                    ScheduleChip(title: tr("every_day"), selected: draft.weekdays == ScheduleRules.everyDay, choice: .single) { draft.weekdays = ScheduleRules.everyDay }
                    ScheduleChip(title: tr("mon_fri"), selected: draft.weekdays == ScheduleRules.weekdaysOnly, choice: .single) { draft.weekdays = ScheduleRules.weekdaysOnly }
                }
                ScheduleFlow {
                    ForEach(ScheduleRules.dayNames, id: \.0) { d, name in
                        ScheduleChip(title: name, selected: draft.weekdays.contains(d), choice: .multi, spoken: ScheduleRules.dayFull(d)) { draft.toggleDay(d) }
                    }
                }
                SectionTitle(tr("preview"))
                preview
                SettingRow(title: tr("advanced"), subtitle: advancedSummary, symbol: "slider.horizontal.3") { advanced = true }
            }
            .padding(20).frame(maxWidth: 680).frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom) { saveBar }
        .sheet(isPresented: $advanced) { AdvancedSheet(rules: $draft.rules) }
        .sheet(isPresented: $customTime) { TimeSheet(minutes: $draft.minutes) }
    }

    private var advancedSummary: String {
        let r = draft.rules
        return tr("value_overdue_after_value", ReminderRules.repeatText(r.repeatEveryMin), r.overdueAfterMin)
    }

    /// What the person will see. Display only: nothing is sent from here.
    private var preview: some View {
        let custom = draft.customQuestion.trimmingCharacters(in: .whitespacesAndNewlines)
        let question = draft.kind == .custom ? (custom.isEmpty ? tr("your_question") : custom) : draft.kind.question
        return Card {
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: "\(ScheduleRules.hm(draft.minutes)) · \(ScheduleRules.days(draft.weekdays))").font(.footnote.weight(.semibold)).foregroundStyle(Brand.inkSecondary)
                Text(question).font(.title3.weight(.bold)).foregroundStyle(Brand.ink)
                Text(draft.kind.action).font(.headline).foregroundStyle(Brand.primary)
                    .frame(maxWidth: .infinity, minHeight: 48).background(Brand.sage, in: Capsule()).accessibilityHidden(true)
                Text("preview_only_nothing_is").font(.subheadline).foregroundStyle(Brand.inkSecondary)
            }
            .accessibilityElement(children: .combine)   // one element: time and days, the question, "preview only"
        }
    }

    private var saveBar: some View {
        VStack(spacing: 8) {
            // Errors are spoken the moment they appear (the field they belong to is the one just changed).
            if let e = draft.error {
                Text(L(e)).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.emergency)
                    .onAppear { A11y.announce(e) }
                    .onChange(of: e) { _, t in A11y.announce(t) }
            }
            if let e = env.schedules.saveError {
                Text(L(e)).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.emergency)
                    .onAppear { A11y.announce(e) }
            }
            Button(env.schedules.saving ? tr("saving") : tr("save_routine")) {
                Task {
                    guard await env.schedules.submit(draft, familyId: env.session.familyId) else { return }
                    initial = draft   // saved on the server: nothing left to lose
                    dismiss()
                }
            }
            .buttonStyle(PrimaryButtonStyle()).disabled(draft.error != nil || env.schedules.saving)
            .onChange(of: env.schedules.saving) { _, b in if b { A11y.announce(tr("saving")) } }
        }
        .padding(.horizontal, 20).padding(.vertical, 12).frame(maxWidth: .infinity)
        .background(Brand.page.shadow(.drop(color: .black.opacity(0.08), radius: 6, y: -2)))
    }
}

/// Reminder, overdue and timezone. Changes apply to the draft at once; Save keeps them.
private struct AdvancedSheet: View {
    @Binding var rules: ReminderRules
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("remind_again_if_not").font(.footnote.weight(.semibold)).foregroundStyle(Brand.inkSecondary)
                    ScheduleFlow {
                        ForEach(ReminderRules.repeatOptions, id: \.self) { m in
                            ScheduleChip(title: ReminderRules.repeatText(m), selected: rules.repeatEveryMin == m, choice: .single) { rules.repeatEveryMin = m }
                        }
                    }
                    Text("schedule_overdue_after").font(.footnote.weight(.semibold)).foregroundStyle(Brand.inkSecondary).padding(.top, 8)
                    ScheduleFlow {
                        ForEach(ReminderRules.overdueOptions, id: \.self) { m in
                            ScheduleChip(title: ReminderRules.overdueText(m), selected: rules.overdueAfterMin == m, choice: .single) { rules.overdueAfterMin = m }
                        }
                    }
                    Toggle("tell_admin_when_overdue", isOn: $rules.notifyAdmins).tint(Brand.primary).frame(minHeight: 48).padding(.top, 8)
                    Text("times_follow_recipients_timezone")
                        .font(.subheadline).foregroundStyle(Brand.inkSecondary)
                    Button("done_short") { dismiss() }.buttonStyle(PrimaryButtonStyle()).padding(.top, 8)
                }
                .padding(20)
            }
            .background(Brand.page)
            .navigationTitle("advanced").navigationBarTitleDisplayMode(.inline)
            .onAppear { A11y.screenChanged() }
        }
        .presentationDetents([.medium, .large])
    }
}

/// Custom time of day.
private struct TimeSheet: View {
    @Binding var minutes: Int
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let date = Binding<Date>(
            get: { Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date() },
            set: { let c = Calendar.current.dateComponents([.hour, .minute], from: $0); minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0) })
        NavigationStack {
            VStack(spacing: 16) {
                DatePicker("time", selection: date, displayedComponents: .hourAndMinute).datePickerStyle(.wheel).labelsHidden()
                Button("done_short") { dismiss() }.buttonStyle(PrimaryButtonStyle())
            }
            .padding(20)
            .navigationTitle("choose_time").navigationBarTitleDisplayMode(.inline)
            .onAppear { A11y.screenChanged() }
        }
        .presentationDetents([.medium])
    }
}

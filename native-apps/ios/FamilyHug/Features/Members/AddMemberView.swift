import SwiftUI

/// G03 Add member: form with a sticky Save and an unsaved-changes guard.
struct AddMemberView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var phone = ""
    @State private var role = UserRole.member
    @State private var mode = UIStyle.standard
    @State private var tried = false
    @State private var busy = false
    @State private var problem: String?
    @State private var askDiscard = false
    @FocusState private var focus: Field?
    private enum Field { case name, phone }

    /// People this account added (not itself): what the plan limit counts.
    private var added: Int { env.members.members(of: env.session.familyId).filter { $0.id != env.session.userId }.count }
    private var dirty: Bool { !name.isEmpty || !phone.isEmpty || role != .member || mode != .standard }
    /// Only an admin hands out the admin role.
    private var roles: [UserRole] { UserRole.allCases.filter { $0 != .admin || env.session.role.canChangeRoles } }

    var body: some View {
        Page(title: tr("add_member")) {
            field(tr("display_name"), text: $name, error: tried ? MemberRules.name(name) : nil)
                .focused($focus, equals: .name).submitLabel(.next).onSubmit { focus = .phone }.textContentType(.name)
            field(tr("phone_number"), text: $phone, error: tried ? MemberRules.phone(phone) : nil)
                .focused($focus, equals: .phone).keyboardType(.numberPad).textContentType(.telephoneNumber)
                .onChange(of: phone) { _, v in phone = String(v.filter(\.isNumber).prefix(10)) }
            SectionTitle(tr("role"))
            ForEach(roles) { r in
                MemberChoiceCard(title: r.title, subtitle: r.hint, symbol: "shield", selected: role == r) { role = r }
            }
            SectionTitle(tr("interface_style"))
            MemberModePicker(current: mode) { mode = $0 }
            if let problem { MemberProblem(text: problem) }
            if let m = env.subscription.limits?.members, m > 0 {
                Text(verbatim: tr("value_members_added_on", added, m, L(env.subscription.planTitle)))
                    .font(.footnote).foregroundStyle(Brand.inkSecondary)
            } else if !env.subscription.loaded {
                Text("loading_plan").font(.footnote).foregroundStyle(Brand.inkSecondary)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .onChange(of: busy) { _, b in if b { A11y.announce(tr("a11y_adding_please_wait")) } }
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("cancel") { if dirty { askDiscard = true } else { dismiss() } }.frame(minWidth: 48, minHeight: 48)
            }
        }
        .interactiveDismissDisabled(dirty)
        .confirmationDialog("discard_changes", isPresented: $askDiscard, titleVisibility: .visible) {
            Button("discard", role: .destructive) { dismiss() }
            Button("keep_editing", role: .cancel) {}
        } message: { Text("unsaved_changes_will_be") }
        .safeAreaInset(edge: .bottom) {
            Button(action: save) {
                if busy { ProgressView().tint(Brand.onPrimary) } else { Text("add") }
            }
            .buttonStyle(PrimaryButtonStyle()).disabled(busy)
            .accessibilityLabel(busy ? tr("a11y_adding_please_wait") : tr("add_member"))
            .accessibilityHint(busy ? "" : tr("a11y_saves_new_member"))
            .padding(.horizontal, 20).padding(.vertical, 8).frame(maxWidth: 680).frame(maxWidth: .infinity).background(.bar)
        }
    }

    private func field(_ label: String, text: Binding<String>, error: String?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L(label)).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.inkSecondary).accessibilityHidden(true)
            TextField(L(label), text: text).font(.body).padding(.horizontal, 16).frame(minHeight: 52)
                .background(Brand.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(error == nil ? Brand.ink.opacity(0.15) : Brand.emergency, lineWidth: error == nil ? 1 : 2))
                // Required, and the error is spoken with the field itself (and announced when it appears).
                .accessibilityLabel(tr("a11y_value_required", L(label)))
                .accessibilityHint(error.map(L) ?? "")
            if let error {
                Label(L(error), systemImage: "exclamationmark.triangle.fill").font(.subheadline.weight(.semibold))
                    .foregroundStyle(Brand.emergency).frame(maxWidth: .infinity, alignment: .leading).accessibilityHidden(true)
            }
        }
    }

    private func save() {
        tried = true
        if let e = MemberRules.name(name) ?? MemberRules.phone(phone) { A11y.announce(e); return }
        guard !busy else { return }
        // Plan limit first: a full plan opens the upgrade sheet instead of failing after a round trip.
        let count = added
        guard env.subscription.canAddMember(currentCount: count) else {
            env.popups.show(.planLimit(tr("value_plan_allows_up_to", L(env.subscription.planTitle), env.subscription.limits?.members ?? 0, count)))
            return
        }
        busy = true; problem = nil; focus = nil
        env.members.bind(env)
        Task {
            let r = await env.members.add(familyId: env.session.familyId, name: name, phone: phone, role: role, mode: mode)
            busy = false
            switch r {
            case .success(let m):
                env.members.flash(tr("value_added", m.name))
                name = ""; phone = ""; role = .member; mode = .standard   // saved: nothing left to lose
                dismiss()
            case .failure(.planLimit): env.popups.show(.planLimit(env.members.planLimitText ?? tr("your_plan_has_reached")))
            case .failure(let f): problem = f.text
            }
        }
    }
}

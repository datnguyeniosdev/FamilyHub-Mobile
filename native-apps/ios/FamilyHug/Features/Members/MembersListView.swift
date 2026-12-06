import SwiftUI

/// G01 Family tab root: members of the selected family. Wide layout: list and the person's settings side by side.
struct MembersListView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router

    var body: some View {
        let store = env.members
        GeometryReader { geo in
            let split = geo.size.width >= 700
            Group {
                if split {
                    HStack(spacing: 0) {
                        list(split: true).frame(width: 340)
                        Divider()
                        detail
                    }
                } else {
                    list(split: false)
                }
            }
            .background(Brand.page)
        }
        .navigationTitle("member").navigationBarTitleDisplayMode(.inline)
        // Wide layout: the detail pane changes in place, so say who is shown now.
        .onChange(of: env.members.selectedId) { _, id in
            if let id, let m = env.members.member(id) { A11y.announce(tr("a11y_now_viewing_value", m.name)) }
        }
        .task { env.members.bind(env); await env.members.refresh() }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { router.push(.familySwitch) } label: { Label("switch_family", systemImage: "arrow.left.arrow.right") }
                    .frame(minWidth: 48, minHeight: 48)
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                if let r = store.removedUndo {
                    UndoBanner(text: tr("value_removed", r.member.name)) { store.undoRemove() }.padding(-8)
                } else if let n = store.notice {
                    Label(L(n), systemImage: "checkmark.circle.fill").font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 16).frame(minHeight: 48).background(Brand.ink, in: Capsule())
                        .accessibilityAddTraits(.updatesFrequently)
                }
                if env.session.role.canAddMembers {
                    Button { router.push(.addMember) } label: { Label("add_member", systemImage: "plus") }
                        .buttonStyle(PrimaryButtonStyle())
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 8).frame(maxWidth: 680)
            .frame(maxWidth: .infinity).background(.bar)
        }
    }

    private func list(split: Bool) -> some View {
        let store = env.members
        let people = store.members(of: env.session.familyId)
        return ScrollView {
            VStack(spacing: 10) {
                if let e = store.loadError {
                    MemberProblem(text: e)
                    Button("try_again") { Task { await store.refresh() } }.buttonStyle(SecondaryButtonStyle())
                }
                if people.isEmpty && store.loading {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 24).accessibilityLabel(tr("a11y_loading"))
                } else if people.isEmpty {
                    EmptyState(title: tr("no_members_yet"), message: tr("invite_your_family_to"), symbol: "person.2")
                }
                ForEach(people) { m in
                    SettingRow(title: m.name, subtitle: tr("%@ · %@", L(m.role.title), memberModeTitle(m.mode)), avatarName: m.name) {
                        if split { store.selectedId = m.id } else { router.push(.memberSettings(m.id)) }
                    }
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Brand.primary, lineWidth: split && store.selectedId == m.id ? 2 : 0))
                    .accessibilityAddTraits(split && store.selectedId == m.id ? [.isSelected] : [])
                    .accessibilityHint(tr("a11y_opens_member_details"))
                }
                if env.session.role.canAddMembers {
                    SettingRow(title: tr("invite_relatives_with_code"), subtitle: tr("code_and_qr_for"), symbol: "qrcode") {
                        router.push(.inviteMember)
                    }
                }
            }
            .padding(20).frame(maxWidth: 680).frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder private var detail: some View {
        if let id = env.members.selectedId, env.members.member(id) != nil {
            MemberSettingsView(id: id, embedded: true).id(id)
        } else {
            EmptyState(title: tr("choose_member"), message: tr("detail_shows_here"), symbol: "person.2")
                .frame(maxHeight: .infinity)
        }
    }
}

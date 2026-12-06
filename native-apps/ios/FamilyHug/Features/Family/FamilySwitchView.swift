import SwiftUI

/// D04 Switch family: one tap selects and changes context for the whole app. Stays on this screen.
struct FamilySwitchView: View {
    @Environment(AppEnvironment.self) private var env

    var body: some View {
        Page(title: tr("switch_family")) {
            SrvStateBanner(state: env.family.loadState) { Task { await env.family.loadFamilies() } }
            ForEach(env.family.families) { f in
                // A demo slug in the session means "the first family" on the server.
                let selected = f.id == env.session.familyId || (UUID(uuidString: env.session.familyId) == nil && f.id == env.family.liveOverview?.id)
                SettingRow(title: f.name, subtitle: tr("value_members", L(f.roleLabel), f.memberCount), avatarName: f.name,
                           onTap: { env.session.familyId = f.id; A11y.announce(tr("a11y_switched_to_value", f.name)) }) {
                    if selected { FamilyStatusPill(tr("selected"), symbol: "checkmark.circle", tint: Brand.success) }
                }
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityHint(selected ? "" : tr("a11y_choose_this_family"))
            }
        }
        .task { env.family.attach(api: env.api); await env.family.loadFamilies() }
    }
}

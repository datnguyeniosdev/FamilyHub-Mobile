import SwiftUI

/// C05 Personal setup: display name and style. Saving enters the family; the Gate switches to the matching Home.
struct SetupProfileView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var name = ""
    @State private var style: UIStyle = .standard
    @State private var tried = false

    var body: some View {
        FormPage(title: tr("personal_setup")) {
            FormField(label: tr("display_name"), text: $name, error: tried ? SetupRules.personName(name) : nil, content: .name)
                .submitLabel(.done).onSubmit(save)
            SectionTitle(tr("interface_style"))
            ForEach(UIStyle.allCases) { s in
                Button { style = s } label: {
                    HStack(spacing: 12) {
                        Image(systemName: s.symbol).font(.title3).foregroundStyle(Brand.primary).frame(width: 40, height: 40)
                            .background(Brand.sage, in: RoundedRectangle(cornerRadius: 12, style: .continuous)).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.title).font(.body.weight(.semibold)).foregroundStyle(Brand.ink)
                            Text(s.hint).font(.subheadline).foregroundStyle(Brand.inkSecondary)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: style == s ? "checkmark.circle.fill" : "circle")
                            .font(.title3).foregroundStyle(style == s ? Brand.primary : Brand.dotOff).accessibilityHidden(true)
                    }
                    .padding(14).frame(maxWidth: .infinity, minHeight: 64)
                    .background(Brand.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(style == s ? Brand.primary : Brand.ink.opacity(0.08), lineWidth: style == s ? 2 : 1))
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(style == s ? [.isSelected, .isButton] : .isButton)
                .accessibilityHint(style == s ? "" : tr("a11y_tap_to_select"))
            }
        } bottom: {
            ActionButton(title: tr("done"), action: save)
        }
        .onAppear { if name.isEmpty { name = env.session.displayName } }
    }

    private func save() {
        tried = true
        guard SetupRules.personName(name) == nil else { return }
        env.setup.finish(name: name, style: style, session: env.session)
    }
}

extension UIStyle {
    var title: String {
        switch self { case .standard: tr("standard"); case .senior: tr("senior"); case .kids: tr("kids") }
    }
    var hint: String {
        switch self {
        case .standard: tr("all_features_navigation_bar")
        case .senior: tr("very_large_text_one")
        case .kids: tr("bright_colors_big_buttons")
        }
    }
    var symbol: String {
        switch self { case .standard: "person"; case .senior: "eye"; case .kids: "face.smiling" }
    }
}

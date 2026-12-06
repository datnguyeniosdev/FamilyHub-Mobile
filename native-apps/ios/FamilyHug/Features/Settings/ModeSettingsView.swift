import SwiftUI

/// A selectable card (radio style). One tap selects, in place.
struct ChoiceCard: View {
    let title: String, subtitle: String, symbol: String, selected: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.title3).foregroundStyle(Brand.primary).frame(width: 40, height: 40)
                    .background(Brand.sage, in: RoundedRectangle(cornerRadius: 12, style: .continuous)).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L(title)).font(.body.weight(.semibold)).foregroundStyle(Brand.ink)
                    Text(L(subtitle)).font(.subheadline).foregroundStyle(Brand.inkSecondary).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle").font(.title3)
                    .foregroundStyle(selected ? Brand.primary : Brand.dotOff).accessibilityHidden(true)
            }
            .padding(14).frame(minHeight: 60)
            .background(selected ? Brand.sage.opacity(0.6) : Brand.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(selected ? Brand.primary : Brand.ink.opacity(0.08), lineWidth: selected ? 2 : 1))
        }
        .buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityElement(children: .ignore).accessibilityLabel(L(title)).accessibilityValue(L(subtitle))
        .accessibilityAddTraits(.isButton)
    }
}

/// L: choose the look. Style never changes permissions.
struct ModeSettingsView: View {
    @Environment(AppEnvironment.self) private var env
    private let hints: [UIStyle: (String, String)] = [
        .standard: (tr("all_features_navigation_bar"), "person"),
        .senior: (tr("very_large_text_one"), "eye"),
        .kids: (tr("bright_colors_big_buttons"), "face.smiling"),   // translated by ChoiceCard
    ]
    var body: some View {
        FHPage(title: tr("interface_style")) {
            ForEach(UIStyle.allCases) { m in
                ChoiceCard(title: styleTitle(m), subtitle: hints[m]!.0, symbol: hints[m]!.1, selected: env.session.style == m) {
                    env.session.style = m
                    A11y.announce(tr("a11y_value_style_selected", styleTitle(m)))
                }
            }
        }
    }
}

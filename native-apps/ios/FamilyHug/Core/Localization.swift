import SwiftUI

/// Settings > Language: system plus every shipped language, the current one selected.
struct LanguageSettingsView: View {
    @Environment(AppEnvironment.self) private var env
    var body: some View {
        Page(title: tr("language")) {
            ForEach(AppLanguage.allCases) { l in
                let on = env.language.choice == l
                SettingRow(title: l.title, symbol: l == .system ? "iphone" : "globe", onTap: {
                    env.language.choice = l
                    A11y.announce(tr("a11y_switched_to_value", l.title))   // spoken in the NEW language
                }) {
                    if on { Image(systemName: "checkmark").foregroundStyle(Brand.primary) }
                }
                .a11yRow(l.title, value: on ? tr("a11y_in_use") : "", button: true)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
            Text("language_applies_at_once").font(.footnote).foregroundStyle(Brand.inkSecondary)
        }
    }
}

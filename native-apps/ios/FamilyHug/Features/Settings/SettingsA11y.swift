import SwiftUI

/// A navigation row read as ONE element: title, then the subtitle as its value, then "button".
struct SettingNav: View {
    let title: String
    var subtitle: String? = nil
    let symbol: String
    var hint: String? = nil
    let action: () -> Void
    var body: some View {
        SettingRow(title: title, subtitle: subtitle, symbol: symbol, onTap: action)
            .a11yRow(title, value: subtitle, hint: hint, button: true)
    }
}

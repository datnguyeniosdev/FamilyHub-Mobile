import SwiftUI
#if !os(watchOS)
import UIKit
#endif

/// Design tokens, ported from `docs/design-tokens.json` (single source of truth in the Flutter design system).
enum Brand {
    // Light values from the design tokens; dark values from the dark palette in docs/v3-mapping.md.
    static let primary = Color(light: 0x005B55, dark: 0x91D5C5)
    /// Text and icons on a `primary` surface.
    static let onPrimary = Color(light: 0xFFFFFF, dark: 0x00201D)
    static let primaryDeep = Color(hex: 0x003D36)
    static let success = Color(light: 0x28764F, dark: 0x7FD1A0)
    static let warning = Color(hex: 0xF6C85F)
    static let emergency = Color(light: 0xC92D2D, dark: 0xFFB4AB)
    static let sage = Color(light: 0xDCECE0, dark: 0x2A3D36)
    static let page = Color(light: 0xF4F8F2, dark: 0x101C19)
    static let surface = Color(light: 0xF8F8F6, dark: 0x1A2924)
    /// Panel behind the onboarding illustrations.
    static let panel = Color(light: 0xE3EBDF, dark: 0x1A2924)
    static let ink = Color(light: 0x202B28, dark: 0xE6F0EC)
    static let inkSecondary = Color(light: 0x52665D, dark: 0xA9BDB4)
    static let dotOff = Color(light: 0x91A89A, dark: 0x4C6258)
}

extension Color {
    /// A colour that follows light and dark appearance.
    init(light: UInt32, dark: UInt32) {
        #if os(watchOS)
        self.init(hex: dark)   // the watch is always dark
        #else
        self.init(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
        #endif
    }
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255)
    }
}

/// Presentation style. Never changes permissions.
enum UIStyle: String, CaseIterable, Identifiable {
    case standard, senior, kids
    var id: String { rawValue }
    var checkInDiameter: CGFloat { switch self { case .standard: 220; case .senior: 260; case .kids: 240 } }
    var primaryHeight: CGFloat { switch self { case .standard: 60; case .senior: 76; case .kids: 64 } }
    var minTouch: CGFloat { self == .senior ? 64 : 48 }
}

private struct StyleKey: EnvironmentKey { static let defaultValue = UIStyle.standard }
extension EnvironmentValues {
    var uiStyle: UIStyle {
        get { self[StyleKey.self] }
        set { self[StyleKey.self] = newValue }
    }
}

#if !os(watchOS)
extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}
#endif

/// Filled call-to-action: Family Hug teal, readable text in both appearances, min height 52.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline).foregroundStyle(Brand.onPrimary)
            .lineLimit(1).minimumScaleFactor(0.8)   // a button label is one line, always
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Brand.primary.opacity(enabled ? 1 : 0.4), in: Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline).foregroundStyle(Brand.primary)
            .lineLimit(1).minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Brand.primary.opacity(0.14), in: Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

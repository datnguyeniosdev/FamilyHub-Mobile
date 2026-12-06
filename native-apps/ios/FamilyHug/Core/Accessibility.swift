import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Helpers for VoiceOver. Rules every screen follows (docs/native-a11y.md):
///  - one control = one spoken sentence: what it is, its state, what it does;
///  - a state that changes in place (confirmed, sent, failed) is ANNOUNCED, not only redrawn;
///  - meaning never rests on colour or position alone.
enum A11y {
    /// Speaks [text] now (queued after the current speech). Safe to call from anywhere on the main actor.
    @MainActor static func announce(_ text: String) {
        #if canImport(UIKit) && !os(watchOS)
        UIAccessibility.post(notification: .announcement, argument: L(text))
        #endif
    }
    /// Tells VoiceOver the screen changed (new pane, sheet): focus moves to the top.
    @MainActor static func screenChanged() {
        #if canImport(UIKit) && !os(watchOS)
        UIAccessibility.post(notification: .screenChanged, argument: nil)
        #endif
    }
}

extension View {
    /// Joins a row into one VoiceOver element with a clear label and optional value and hint.
    func a11yRow(_ label: String, value: String? = nil, hint: String? = nil, button: Bool = false) -> some View {
        accessibilityElement(children: .ignore)
            .accessibilityLabel(L(label))
            .accessibilityValue(value.map(L) ?? "")
            .accessibilityHint(hint.map(L) ?? "")
            .accessibilityAddTraits(button ? .isButton : [])
    }
    /// A section heading (VoiceOver heading rotor).
    func a11yHeading() -> some View { accessibilityAddTraits(.isHeader) }
}

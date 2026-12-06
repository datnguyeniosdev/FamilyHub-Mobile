import SwiftUI

/// Two round header buttons (style, inbox) with equal size and spacing. Each target stays 48 pt (64 in Senior).
/// Both only navigate (browse).
struct HeaderActions: View {
    @Environment(Router.self) private var router
    @Environment(\.uiStyle) private var style

    var body: some View {
        HStack(spacing: 8) {
            button("paintpalette", tr("interface_style")) { router.push(.modeSettings) }
            button("bell", tr("notifications")) { router.push(.inbox) }
        }
    }

    private func button(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.title3).foregroundStyle(Brand.ink)
                .frame(width: style.minTouch, height: style.minTouch)
                .background(Brand.surface, in: Circle())
                .overlay(Circle().stroke(Brand.ink.opacity(0.1)))
                .contentShape(Circle())
        }
        .accessibilityLabel(L(label))
        .accessibilityAddTraits(.isButton)
    }
}

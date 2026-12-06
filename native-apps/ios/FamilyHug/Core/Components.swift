import SwiftUI

/// Shared building blocks. Feature screens use these instead of styling their own rows, cards and headers.

struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(L(text)).font(.title3.weight(.bold)).foregroundStyle(Brand.ink)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
            .accessibilityAddTraits(.isHeader)
    }
}

struct Card<Content: View>: View {
    var tint: Color = Brand.surface
    @ViewBuilder var content: Content
    var body: some View {
        content.padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(tint, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Brand.ink.opacity(0.08)))
    }
}

struct AvatarView: View {
    let name: String
    var size: CGFloat = 44
    var body: some View {
        Text(String(name.split(separator: " ").last?.prefix(1) ?? "?")).font(.system(size: size * 0.4, weight: .bold))
            .foregroundStyle(Brand.primaryDeep).frame(width: size, height: size)
            .background(Brand.sage, in: Circle())
            .overlay(Circle().stroke(Brand.primary.opacity(0.3), lineWidth: 1))   // visible on a sage card too
            .accessibilityHidden(true)
    }
}

/// A tappable row: leading symbol or avatar, title, subtitle, trailing view or chevron. Min height 56 (Senior 88).
struct SettingRow<Trailing: View>: View {
    var title: String
    var subtitle: String? = nil
    var symbol: String? = nil
    var avatarName: String? = nil
    var onTap: (() -> Void)? = nil
    @ViewBuilder var trailing: Trailing
    @Environment(\.uiStyle) private var style

    var body: some View {
        let row = HStack(spacing: 12) {
            if let a = avatarName { AvatarView(name: a) }
            else if let s = symbol {
                Image(systemName: s).font(.title3).foregroundStyle(Brand.primary).frame(width: 40, height: 40)
                    .background(Brand.sage, in: RoundedRectangle(cornerRadius: 12, style: .continuous)).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(L(title)).font(.body.weight(.semibold)).foregroundStyle(Brand.ink)
                if let subtitle { Text(L(subtitle)).font(.subheadline).foregroundStyle(Brand.inkSecondary) }
            }
            Spacer(minLength: 8)
            trailing
            if onTap != nil && Trailing.self == EmptyView.self {
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Brand.inkSecondary)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 14).frame(minHeight: style == .senior ? 88 : 60)
        .background(Brand.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Brand.ink.opacity(0.08)))
        if let onTap {
            Button(action: onTap) { spoken(row) }.buttonStyle(.plain)
                .accessibilityAddTraits(.isButton)
        } else { spoken(row) }
    }

    /// One VoiceOver element: label = title, value = subtitle, hint when it opens something. With a custom trailing view
    /// (switch, value, check) the children stay readable and are combined; a bare trailing view that is interactive on its
    /// own is left alone (no onTap).
    @ViewBuilder private func spoken(_ row: some View) -> some View {
        if Trailing.self == EmptyView.self {
            row.accessibilityElement(children: .ignore)
                .accessibilityLabel(L(title)).accessibilityValue(subtitle.map(L) ?? "")
                .accessibilityHint(onTap != nil ? tr("a11y_double_tap_to_open") : "")
        } else if onTap != nil {
            row.accessibilityElement(children: .combine)
        } else { row }
    }
}
extension SettingRow where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil, symbol: String? = nil, avatarName: String? = nil, onTap: (() -> Void)? = nil) {
        self.init(title: title, subtitle: subtitle, symbol: symbol, avatarName: avatarName, onTap: onTap) { EmptyView() }
    }
}

struct EmptyState: View {
    let title: String, message: String, symbol: String
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol).font(.largeTitle).foregroundStyle(Brand.inkSecondary).accessibilityHidden(true)
            Text(L(title)).font(.headline).foregroundStyle(Brand.ink)
            Text(L(message)).font(.subheadline).foregroundStyle(Brand.inkSecondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(32)
        .accessibilityElement(children: .combine)   // title then message, one stop
    }
}

/// Standard scrolling page: title, constrained reading width, page background. Navigation bar comes from the stack.
struct Page<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) { content }
                .padding(20).frame(maxWidth: 680).frame(maxWidth: .infinity)
        }
        .background(Brand.page)
        .navigationTitle(L(title)).navigationBarTitleDisplayMode(.inline)
    }
}

/// Placeholder for a screen that is not ported yet.
struct StubScreen: View {
    let title: String
    var body: some View {
        Page(title: title) { EmptyState(title: title, message: tr("not_available_in_native"), symbol: "hammer") }
    }
}

/// Toast-like confirmation with Undo, in place (no new screen).
struct UndoBanner: View {
    let text: String
    let onUndo: () -> Void
    var body: some View {
        HStack {
            Text(L(text)).foregroundStyle(.white)
            Spacer()
            Button("undo", action: onUndo).foregroundStyle(Brand.warning).frame(minHeight: 48)
                .accessibilityHint(L(text))
        }
        .padding(.horizontal, 16).background(Brand.ink, in: Capsule()).padding(16)
        .accessibilityElement(children: .contain)   // the text is read, and the Undo button stays its own stop
        .onAppear { A11y.announce(text) }           // it appears without a navigation, so say it (rule 4)
    }
}

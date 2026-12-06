import SwiftUI

/// Form building blocks shared by the Auth and Setup screens (kept inside these folders).

/// Scrolling form with the primary action pinned above the keyboard. The bar follows the keyboard (safe-area inset).
struct FormPage<Content: View, Bottom: View>: View {
    let title: String
    @ViewBuilder var content: Content
    @ViewBuilder var bottom: Bottom
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) { content }
                .padding(20).frame(maxWidth: 560).frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Brand.page)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 8) { bottom }
                .padding(.horizontal, 20).padding(.vertical, 12)
                .frame(maxWidth: 560).frame(maxWidth: .infinity)
                .background(Brand.page.opacity(0.96))
        }
        .navigationTitle(L(title)).navigationBarTitleDisplayMode(.inline)
        .onAppear { A11y.screenChanged() }
    }
}

/// Primary button that keeps its size while loading and ignores taps meanwhile.
struct ActionButton: View {
    let title: String
    var loading = false
    var enabled = true
    let action: () -> Void
    var body: some View {
        Button { if !loading { action() } } label: {
            Text(L(title)).opacity(loading ? 0 : 1)
                .overlay { if loading { ProgressView().tint(Brand.onPrimary) } }
        }
        .buttonStyle(PrimaryButtonStyle()).disabled(!enabled)
        .accessibilityLabel(loading ? tr("a11y_value_working", L(title)) : L(title))
        // Loading is spoken once when it starts (the spinner has no words of its own).
        .onChange(of: loading) { _, l in if l { A11y.announce(tr("a11y_working")) } }
    }
}

/// Labelled text field with the error shown inline under it. For VoiceOver the field is ONE element: its label says
/// the field is required, the hint is the error (or `help`, e.g. the password rule), and a new error is announced.
struct FormField: View {
    let label: String
    @Binding var text: String
    var hint = ""
    /// Spoken after the label while there is no error (a rule the person must know before typing).
    var help: String? = nil
    var error: String? = nil
    var secure = false
    var keyboard: UIKeyboardType = .default
    var content: UITextContentType? = nil
    var capitalization: TextInputAutocapitalization = .never
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L(label)).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.ink).accessibilityHidden(true)
            Group {
                if secure { SecureField(L(hint), text: $text) } else { TextField(L(hint), text: $text) }
            }
            .accessibilityLabel(tr("a11y_value_required", L(label)))
            .accessibilityHint(error.map(L) ?? help.map(L) ?? "")
            .keyboardType(keyboard).textContentType(content)
            .textInputAutocapitalization(capitalization).autocorrectionDisabled()
            .font(.body).padding(.horizontal, 14).frame(minHeight: 52)
            .background(Brand.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(error == nil ? Brand.ink.opacity(0.15) : Brand.emergency, lineWidth: error == nil ? 1 : 2))
            if let error {
                Label(L(error), systemImage: "exclamationmark.circle.fill").font(.footnote.weight(.semibold))
                    .foregroundStyle(Brand.emergency).accessibilityHidden(true)   // spoken as the field's hint
            }
        }
        .onChange(of: error) { _, e in if let e { A11y.announce(e) } }
    }
}

/// Failure banner above the form (never a dialog).
struct ErrorBanner: View {
    let text: String?
    var body: some View {
        if let text {
            Label(L(text), systemImage: "exclamationmark.triangle.fill").font(.subheadline.weight(.bold))
                .foregroundStyle(Brand.emergency).frame(maxWidth: .infinity, alignment: .leading).padding(14)
                .background(Brand.emergency.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .onAppear { A11y.announce(text) }
                .onChange(of: text) { _, t in A11y.announce(t) }
        }
    }
}

/// Plain teal text link with an optional grey prefix.
struct TextLink: View {
    var prefix: String? = nil
    let title: String
    let action: () -> Void
    var body: some View {
        HStack(spacing: 4) {
            if let prefix { Text(L(prefix)).foregroundStyle(Brand.inkSecondary).accessibilityHidden(true) }
            // The question and the link are one button for VoiceOver: "Chưa có tài khoản? Tạo mới".
            Button(L(title), action: action).fontWeight(.semibold).foregroundStyle(Brand.primary)
                .accessibilityLabel(prefix.map { tr("%@ %@", L($0), L(title)) } ?? L(title))
        }
        .font(.body).frame(minHeight: 48)
    }
}

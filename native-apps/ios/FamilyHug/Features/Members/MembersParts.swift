import SwiftUI
import CoreImage.CIFilterBuiltins

/// Pieces shared by the Members screens (kept inside this feature folder).

func memberModeTitle(_ m: UIStyle) -> String {
    switch m { case .standard: tr("standard"); case .senior: tr("senior"); case .kids: tr("kids") }
}
func memberModeHint(_ m: UIStyle) -> String {
    switch m {
    case .standard: tr("all_features_navigation_bar")
    case .senior: tr("very_large_text_one")
    case .kids: tr("bright_colors_big_buttons")
    }
}

/// A code read out one character at a time ("1 2 3 4 5 6"), so VoiceOver does not say "one hundred twenty-three thousand".
func spokenCode(_ code: String) -> String { tr("code_value", code.map(String.init).joined(separator: " ")) }
/// A phone number read digit by digit.
func spokenPhone(_ phone: String) -> String { phone.map(String.init).joined(separator: " ") }
func memberModeSymbol(_ m: UIStyle) -> String {
    switch m { case .standard: "person"; case .senior: "eye"; case .kids: "face.smiling" }
}

/// A page that is a pushed screen (title in the bar) or the right pane of a wide layout (no bar title, no Back).
struct MembersPage<Content: View>: View {
    let title: String
    var embedded = false
    @ViewBuilder var content: Content
    var body: some View {
        if embedded {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) { content }
                    .padding(20).frame(maxWidth: 680).frame(maxWidth: .infinity)
            }
            .background(Brand.page)
        } else {
            Page(title: title) { content }
        }
    }
}

/// One tap picks one option. Selected state is drawn and announced.
struct MemberChoiceCard: View {
    let title: String
    var subtitle: String? = nil
    let symbol: String
    let selected: Bool
    var enabled = true
    let onTap: () -> Void
    @Environment(\.uiStyle) private var style

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.title3).foregroundStyle(Brand.primary).frame(width: 40, height: 40)
                    .background(Brand.sage, in: RoundedRectangle(cornerRadius: 12, style: .continuous)).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L(title)).font(.body.weight(.semibold)).foregroundStyle(Brand.ink)
                    if let subtitle { Text(L(subtitle)).font(.subheadline).foregroundStyle(Brand.inkSecondary).multilineTextAlignment(.leading) }
                }
                Spacer(minLength: 8)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle").font(.title2)
                    .foregroundStyle(selected ? Brand.primary : Brand.dotOff).accessibilityHidden(true)
            }
            .padding(.horizontal, 16).padding(.vertical, 10).frame(minHeight: style == .senior ? 88 : 60)
            .background(selected ? Brand.sage.opacity(0.7) : Brand.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(selected ? Brand.primary : Brand.ink.opacity(0.08), lineWidth: selected ? 2 : 1))
            .opacity(enabled ? 1 : 0.6)
        }
        .buttonStyle(.plain).disabled(!enabled)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

struct MemberToggleRow: View {
    let title: String
    var subtitle: String? = nil
    @Binding var isOn: Bool
    /// Locked rows are always on and cannot be switched (SOS).
    var locked = false
    @Environment(\.uiStyle) private var style

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(L(title)).font(.body.weight(.semibold)).foregroundStyle(Brand.ink)
                if let subtitle { Text(L(subtitle)).font(.subheadline).foregroundStyle(Brand.inkSecondary) }
            }
            Spacer(minLength: 8)
            if locked { Image(systemName: "lock.fill").foregroundStyle(Brand.inkSecondary).accessibilityHidden(true) }
            Toggle(L(title), isOn: locked ? .constant(true) : $isOn).labelsHidden().tint(Brand.primary).disabled(locked)
        }
        .padding(.horizontal, 16).padding(.vertical, 8).frame(minHeight: style == .senior ? 88 : 60)
        .background(Brand.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Brand.ink.opacity(0.08)))
        .accessibilityElement(children: .combine)
        .accessibilityHint(locked ? tr("a11y_always_on_cannot_be") : "")
    }
}

/// Notification switches for one person. SOS is shown on and locked.
struct MemberNotificationPrefsSection: View {
    @Binding var prefs: MemberNotificationPrefs
    var body: some View {
        VStack(spacing: 8) {
            MemberChoiceCard(title: "Peace of Mind", subtitle: tr("only_alert_when_attention"),
                             symbol: "shield", selected: !prefs.confirmations) { prefs.confirmations = false }
            MemberChoiceCard(title: "Stay Connected", subtitle: tr("also_alert_each_time"),
                             symbol: "heart", selected: prefs.confirmations) { prefs.confirmations = true }
            Spacer().frame(height: 4)
            MemberToggleRow(title: tr("check_in_reminders"), subtitle: tr("alert_when_check_in"), isOn: $prefs.reminders)
            MemberToggleRow(title: tr("overdue_alerts"), subtitle: tr("alert_when_someone_has"), isOn: $prefs.overdueAlerts)
            MemberToggleRow(title: tr("help_sos_alerts"), subtitle: tr("always_on_so_you"), isOn: .constant(true), locked: true)
            MemberToggleRow(title: tr("sound_and_haptics"), isOn: $prefs.sound)
            MemberToggleRow(title: tr("quiet_hours_22_00"), subtitle: tr("mutes_reminders_and_overdue"), isOn: $prefs.quietHours)
        }
    }
}

struct MemberModePicker: View {
    let current: UIStyle
    var enabled = true
    let onSelect: (UIStyle) -> Void
    var body: some View {
        VStack(spacing: 10) {
            ForEach(UIStyle.allCases) { m in
                MemberChoiceCard(title: memberModeTitle(m), subtitle: memberModeHint(m), symbol: memberModeSymbol(m),
                                 selected: current == m, enabled: enabled) { onSelect(m) }
            }
        }
    }
}

/// Role text colour: errors read as errors, in text as well as colour. Spoken as soon as it appears or changes.
struct MemberProblem: View {
    let text: String
    var body: some View {
        Label(L(text), systemImage: "exclamationmark.triangle.fill").font(.subheadline.weight(.semibold))
            .foregroundStyle(Brand.emergency).frame(maxWidth: .infinity, alignment: .leading)
            .onAppear { A11y.announce(text) }
            .onChange(of: text) { _, t in A11y.announce(t) }
    }
}

struct QRCodeView: View {
    let text: String
    let label: String
    var body: some View {
        let f = CIFilter.qrCodeGenerator()
        f.message = Data(text.utf8)
        let ci = f.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        return Group {
            if let ci, let cg = CIContext().createCGImage(ci, from: ci.extent) {
                Image(decorative: cg, scale: 1).interpolation(.none).resizable().scaledToFit()
            } else { Image(systemName: "qrcode").resizable().scaledToFit() }
        }
        .padding(10).background(.white, in: RoundedRectangle(cornerRadius: 12))
        .frame(width: 180, height: 180).accessibilityLabel(L(label))
    }
}

/// Status line chip: text + icon, never colour alone.
struct MemberChip: View {
    let text: String
    let symbol: String
    var late = false
    var body: some View {
        Label(L(text), systemImage: symbol).font(.subheadline.weight(.semibold))
            .foregroundStyle(late ? Brand.emergency : Brand.primary)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background((late ? Brand.emergency : Brand.primary).opacity(0.12), in: Capsule())
    }
}

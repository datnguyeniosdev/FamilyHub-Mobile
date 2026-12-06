import SwiftUI

/// The one big check-in button: raised base, recessed ring, dark teal face. Same on every screen it appears.
struct HeroCheckInButton: View {
    let state: HeroState
    let symbol: String
    let label: String
    let diameter: CGFloat
    let action: () -> Void

    private var enabled: Bool {
        switch state { case .pending, .failed, .queued: true; default: false }
    }

    private var text: (title: String, sub: String) {
        switch state {
        case .pending: (L(label), tr("tap_once"))
        case .submitting: (tr("sending_progress"), "")
        case .confirmed: (tr("reported"), "")             // the line under the button already says who got it
        case .alreadyConfirmed: (tr("reported"), "")
        case .queued: (tr("could_not_send"), tr("tap_to_send_again"))
        case .failed: (tr("could_not_send"), tr("tap_to_try_again"))
        case .notDue(let at): (tr("not_due_yet"), at.map { tr("opens_at_value", $0) } ?? "")
        case .expired: (tr("status_overdue"), "")
        }
    }

    private var faceIsPrimary: Bool {
        switch state { case .confirmed, .alreadyConfirmed, .expired, .notDue, .queued, .failed: false; default: true }
    }

    private var face: Color {
        switch state {
        case .confirmed, .alreadyConfirmed: Brand.success
        case .expired, .notDue: Color(hex: 0x6B7C74)
        case .queued, .failed: Color(hex: 0x8A5A00)
        default: Brand.primary
        }
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(Brand.sage).shadow(color: .black.opacity(0.18), radius: 14, y: 8)
                Circle().fill(Color.black.opacity(0.12)).padding(diameter * 0.045)          // recessed ring
                Circle().fill(face).padding(diameter * 0.075)
                    .shadow(color: Brand.primaryDeep.opacity(0.5), radius: 0, y: 6)
                VStack(spacing: 6) {
                    if state == .submitting {
                        ProgressView().tint(Brand.onPrimary).scaleEffect(1.6)
                    } else {
                        Image(systemName: stateSymbol).font(.system(size: diameter * 0.2, weight: .semibold))
                    }
                    Text(text.title).font(.title2.weight(.bold)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
                    if !text.sub.isEmpty { Text(text.sub).font(.callout).multilineTextAlignment(.center) }
                }
                .foregroundStyle(faceIsPrimary ? Brand.onPrimary : .white)
                .padding(diameter * 0.16)
            }
            .frame(width: diameter, height: diameter)
        }
        .buttonStyle(PressScaleStyle())
        .disabled(!enabled)
        // label = the action, value = the state, hint = what a tap does.
        .accessibilityLabel(CheckInA11y.label(label))
        .accessibilityValue(CheckInA11y.value(state))
        .accessibilityHint(CheckInA11y.hint(state))
        .accessibilityAddTraits(.isButton)
    }

    private var stateSymbol: String {
        switch state {
        case .confirmed, .alreadyConfirmed: "checkmark"
        case .queued, .failed: "arrow.clockwise"
        case .notDue: "clock"
        case .expired: "xmark"
        default: symbol
        }
    }
}

struct PressScaleStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Spoken text for the check-in, built here so it can be unit tested. Everything returned is already in the app language.
enum CheckInA11y {
    static func label(_ actionLabel: String) -> String { L(actionLabel) }

    /// The state, spoken after the label. Empty while waiting for a tap (the hint says what to do).
    static func value(_ s: HeroState) -> String {
        switch s {
        case .pending: ""
        case .submitting: tr("sending")
        case .confirmed, .alreadyConfirmed: tr("reported")
        case .queued: tr("not_sent_will_be")
        case .failed: tr("could_not_send")
        case .notDue(let at): at.map { tr("not_time_yet_opens", $0) } ?? tr("not_due_yet")
        case .expired: tr("status_overdue")
        }
    }

    static func hint(_ s: HeroState) -> String {
        switch s {
        case .pending: tr("double_tap_to_tell")
        case .queued: tr("double_tap_to_send")
        case .failed: tr("double_tap_to_try")
        default: ""
        }
    }

    /// Spoken once when a send finishes (never for the first load). Nil = stay quiet.
    static func announcement(_ s: HeroState) -> String? {
        switch s {
        case .confirmed: tr("reported_your_family_got")
        case .queued: tr("not_sent_to_your")
        case .failed: tr("could_not_send_tap")
        case .expired: tr("check_in_time_has")
        case .notDue: tr("not_due_yet_no")
        default: nil
        }
    }
}

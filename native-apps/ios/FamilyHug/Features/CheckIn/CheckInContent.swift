import SwiftUI

/// F01. Question, one button, status line, recipients. No tabs, no SOS, no second button.
struct CheckInContent: View {
    @Bindable var model: CheckInViewModel
    @Environment(\.uiStyle) private var style
    /// Called before the first load (the iOS app attaches the server repository here; the watch shares this file).
    var prepare: () -> Void = {}
    /// Upper limit for the button when the window is short (open Duo, landscape). Nil = the style's own size.
    var maxDiameter: CGFloat? = nil
    /// Narrow window (folded Duo outer screen): smaller question text, and the button sits in the middle of the free space.
    var compact = false

    var body: some View {
        VStack(spacing: 16) {
            if let o = model.occurrence {
                Text(L(o.question)).font(compact ? .title2.weight(.bold) : .largeTitle.weight(.bold)).multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                HeroCheckInButton(state: model.state, symbol: o.symbol, label: o.actionLabel,
                                  diameter: min(style.checkInDiameter, maxDiameter ?? .infinity)) { Task { await model.confirm() } }
                Spacer(minLength: 8)
                Text(L(status)).font(.body).multilineTextAlignment(.center)
                    .accessibilityAddTraits(.updatesFrequently)
                Text(tr("receives_news_value", o.recipients.joined(separator: ", ")))
                    .font(.subheadline).foregroundStyle(Brand.inkSecondary)
            } else if model.noneDue {
                Text("nothing_to_confirm_right").font(.title3).multilineTextAlignment(.center).foregroundStyle(Brand.inkSecondary)
            } else if model.loadFailed {
                Button("try_again") { Task { await model.load() } }.buttonStyle(.borderedProminent).tint(Brand.primary)
            } else {
                ProgressView().accessibilityLabel(tr("a11y_loading"))
            }
        }
        .padding(24)
        .frame(maxWidth: 560, maxHeight: compact ? .infinity : nil)
        .task {
            prepare()
            await model.load()
        }
        // A result that changes in place is spoken, because nothing else tells a blind user (rule 4). Only after a send.
        .onChange(of: model.state) { old, new in
            if old == .submitting, let t = CheckInA11y.announcement(new) { A11y.announce(t) }
        }
        .onChange(of: model.loadFailed) { _, failed in if failed { A11y.announce(tr("a11y_could_not_load_tap")) } }
    }

    private var status: String {
        switch model.state {
        case .pending: tr("tap_button_to_tell_your")
        case .submitting: tr("sending_to_your_family")
        case .confirmed: tr("your_family_got_it")
        case .alreadyConfirmed: tr("you_have_already_checked")
        case .queued: tr("not_sent_to_your")
        case .failed: tr("could_not_send_tap")
        case .notDue: tr("not_due_yet_no")
        case .expired: tr("check_in_time_has")
        }
    }
}

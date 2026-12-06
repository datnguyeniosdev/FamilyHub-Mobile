import SwiftUI

struct CheckInView: View {
    @EnvironmentObject var link: PhoneLink
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric private var labelSize: CGFloat = 15
    let state: WatchState
    let masked: Bool

    var body: some View {
        let str = Strings(lang: state.lang)
        VStack(spacing: 6) {
            StaleBadge(state: state)
            if let ci = state.checkIn {
                let cs = link.checkState ?? ci.state
                let label = str.label(cs, action: masked ? nil : ci.actionLabel)
                Button { link.checkIn() } label: {
                    VStack(spacing: 4) {
                        if cs == .sending { ProgressView().tint(cs.textColor) }
                        else { Image(systemName: cs.icon).font(.title3.weight(.semibold)) }
                        Text(label).font(.system(size: labelSize, weight: .semibold))
                            .multilineTextAlignment(.center).minimumScaleFactor(0.6).lineLimit(2)
                    }
                    .foregroundStyle(cs.textColor)
                    .padding(8)
                    .frame(width: 112, height: 112) // same size and place in every state
                    .background(Circle().fill(cs.color))
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .frame(minWidth: 44, minHeight: 44)
                .disabled(!cs.tappable)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: cs)
                .accessibilityLabel(label)
                .accessibilityValue(status(cs, ci, str) ?? "")
                .accessibilityHint(cs.tappable ? str.imOK : "")

                if let line = status(cs, ci, str) {
                    Text(line).font(.footnote).foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center).minimumScaleFactor(0.7).lineLimit(3)
                        .accessibilityAddTraits(.updatesFrequently)
                }
            } else {
                Text(str.noRequest).font(.headline).multilineTextAlignment(.center).minimumScaleFactor(0.7)
            }
        }
    }

    /// Status line under the button: honest, never success without a confirmed reply.
    private func status(_ cs: CheckState, _ ci: CheckIn, _ str: Strings) -> String? {
        switch cs {
        case .sending: return str.sending
        case .confirmed, .alreadyConfirmed:
            return Iso.hhmm(ci.confirmedAt).map(str.sentAt)
        case .queued: return str.waiting
        case .failed: return link.failure == .notReachable ? str.phoneNotReachable : str.couldNotSend
        case .notDue: return masked ? nil : (ci.dueLabel ?? state.next?.time)
        case .expired: return nil
        case .pending:
            if !link.reachable { return str.phoneNotReachable }
            return masked ? nil : ci.question
        }
    }
}

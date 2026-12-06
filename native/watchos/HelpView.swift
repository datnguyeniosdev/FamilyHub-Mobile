import SwiftUI
import WatchKit

struct HelpView: View {
    @EnvironmentObject var link: PhoneLink
    let state: WatchState
    let masked: Bool

    var body: some View {
        let str = Strings(lang: state.lang)
        VStack(spacing: 8) {
            Button { link.sendSOS() } label: {
                HStack(spacing: 8) {
                    Image(systemName: icon).font(.title3.weight(.bold))
                    Text(title(str)).font(.headline.weight(.bold)).minimumScaleFactor(0.6).lineLimit(2)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(RoundedRectangle(cornerRadius: 28).fill(Theme.emergency))
            }
            .buttonStyle(.plain)
            .disabled(link.sos != .idle && link.sos != .failed)
            .accessibilityLabel(title(str))

            if link.sos == .failed {
                Text(str.couldNotSendCall).font(.footnote.weight(.semibold)).multilineTextAlignment(.center)
                    .minimumScaleFactor(0.7).accessibilityAddTraits(.updatesFrequently)
            }
            if let c = state.call, !masked { CallButton(call: c, str: str) }
        }
    }

    private var icon: String {
        switch link.sos {
        case .sending: return "ellipsis"
        case .sent: return "checkmark"
        case .failed: return "arrow.clockwise"
        case .idle: return "exclamationmark.triangle.fill"
        }
    }
    private func title(_ str: Strings) -> String {
        switch link.sos {
        case .sending: return str.sending
        case .sent: return str.sent
        case .failed: return str.tryAgain
        case .idle: return str.needHelp
        }
    }
}

/// Opens the system dialer. It only starts the call; it never claims it connected.
struct CallButton: View {
    let call: CallTarget
    let str: Strings
    var body: some View {
        Button {
            let digits = call.phone.filter { $0.isNumber || $0 == "+" }
            if let url = URL(string: "tel:\(digits)") { WKApplication.shared().openSystemURL(url) }
        } label: {
            Label(str.call(call.name), systemImage: "phone.fill")
                .frame(maxWidth: .infinity, minHeight: 44).minimumScaleFactor(0.7)
        }
        .tint(Theme.primary)
        .accessibilityLabel(str.call(call.name))
    }
}

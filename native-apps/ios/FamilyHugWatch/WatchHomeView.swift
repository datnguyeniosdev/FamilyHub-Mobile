import SwiftUI

/// Wrist check-in: the question, one button, one status line. Same view model as iPhone, so success is shown only after
/// the server accepted and offline is drawn as waiting. Phone link (WatchConnectivity) is not wired yet.
struct WatchHomeView: View {
    @State private var model: CheckInViewModel

    init(repo: CheckInRepository) {
        #if DEBUG
        _model = State(initialValue: CheckInViewModel(id: "oc-demo", repo: repo))
        #else
        _model = State(initialValue: CheckInViewModel(id: "next", repo: repo))
        #endif
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                if let o = model.occurrence {
                    Text(L(o.question)).font(.headline).multilineTextAlignment(.center)
                    HeroCheckInButton(state: model.state, symbol: o.symbol, label: o.actionLabel, diameter: 120) {
                        Task { await model.confirm() }
                    }
                    Text(L(status)).font(.footnote).multilineTextAlignment(.center)
                } else if model.loadFailed {
                    Button(tr("try_again")) { Task { await model.load() } }
                } else {
                    ProgressView()
                }
            }
            .padding(.horizontal, 4)
        }
        .task { await model.load() }
    }

    private var status: String {
        switch model.state {
        case .pending: tr("tap_button_to_tell")
        case .submitting: tr("sending_progress")
        case .confirmed: tr("your_family_got_it")
        case .alreadyConfirmed: tr("you_have_already_checked")
        case .queued: tr("could_not_send_it")
        case .failed: tr("could_not_send_tap")
        case .notDue: tr("not_time_yet")
        case .expired: tr("watch_overdue")
        }
    }
}

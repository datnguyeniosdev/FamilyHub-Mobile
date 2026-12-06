import SwiftUI

/// Pushed check-in (notification, widget, deep link). Same content as Home; the server repository is attached when `env.live`.
struct FocusedCheckInView: View {
    @State private var model: CheckInViewModel
    @Environment(AppEnvironment.self) private var env
    init(id: String, repo: CheckInRepository) { _model = State(initialValue: CheckInViewModel(id: id, repo: repo)) }

    var body: some View {
        CheckInContent(model: model, prepare: { if env.live { model.attach(HTTPCheckInRepository(api: env.api)) } })
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Brand.page)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
    }
}

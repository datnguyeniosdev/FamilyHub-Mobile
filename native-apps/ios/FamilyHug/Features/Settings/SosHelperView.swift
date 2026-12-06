import SwiftUI

/// Any signed-in adult: accept the "nearby helper" role with the code a family gave you.
struct SosHelperView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var code = ""
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        let st = env.settings
        FHPage(title: tr("i_am_nearby_helper")) {
            if !st.serverConnected {
                EmptyState(title: tr("server_connection_needed"), message: "", symbol: "wifi.slash")
            } else {
                Text("if_family_asks_you")
                    .foregroundStyle(Brand.ink)
                Field(label: tr("8_character_code"), text: $code, error: error)
                Button {
                    guard !busy else { return }   // single flight
                    busy = true
                    Task {
                        error = await st.acceptHelperCodeLive(code); busy = false
                        A11y.announce(error ?? tr("role_accepted"))
                    }
                } label: { Label(st.isHelper ? tr("role_accepted") : tr("accept_role"), systemImage: st.isHelper ? "checkmark" : "person.badge.plus") }
                    .buttonStyle(PrimaryButtonStyle()).disabled(st.isHelper || busy)
            }
        }
        .task { if env.live { st.attach(api: env.api) } }
    }
}

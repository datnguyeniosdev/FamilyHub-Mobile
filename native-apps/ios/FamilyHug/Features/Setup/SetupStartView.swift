import SwiftUI

/// C01 Create or join. Root of the setup flow, so no back button; the only way out is signing out.
struct SetupStartView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router

    var body: some View {
        Page(title: tr("your_family")) {
            Text("how_do_you_want").font(.body).foregroundStyle(Brand.inkSecondary)
            SettingRow(title: tr("create_new_family"), subtitle: tr("you_will_be_admin"),
                       symbol: "plus") { router.push(.setupCreate) }
            SettingRow(title: tr("join_with_code"), subtitle: tr("relative_sent_you_code"),
                       symbol: "qrcode") { router.push(.setupJoin) }
            HStack { Spacer(); TextLink(title: tr("sign_out")) { env.session.signOut() }; Spacer() }.padding(.top, 12)
        }
    }
}

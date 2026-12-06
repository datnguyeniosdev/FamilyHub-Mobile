import SwiftUI
import UIKit

@main
struct FamilyHugApp: App {
    @State private var env = AppEnvironment()

    init() {
        #if DEBUG
        UIApplication.shared.isIdleTimerDisabled = true   // keep the simulator awake while screens are being tested
        // Test hook: `-fhResetOnboarding` clears the saved flag so a fresh install can be simulated. DEBUG only.
        if ProcessInfo.processInfo.arguments.contains("-fhResetOnboarding") {
            UserDefaults.standard.removeObject(forKey: "fh.onboarded")
        }
        #endif
    }
    var body: some Scene {
        WindowGroup {
            RootView().tint(Brand.primary).environment(env)
        }
    }
}

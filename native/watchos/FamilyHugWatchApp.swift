import SwiftUI

@main
struct FamilyHugWatchApp: App {
    @StateObject private var link = PhoneLink()

    var body: some Scene {
        WindowGroup { ContentView().environmentObject(link) }
    }
}

import SwiftUI

@main
struct FamilyHugWatchApp: App {
    #if DEBUG
    private let repo: CheckInRepository = InMemoryCheckInRepository()
    #else
    private let repo: CheckInRepository = UnavailableCheckInRepository()   // no phone link yet: "try again", never demo data
    #endif
    var body: some Scene {
        WindowGroup { WatchHomeView(repo: repo) }
    }
}

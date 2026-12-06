import SwiftUI
import Observation

/// Everything screens read: the session, one store per feature, and the repositories. Created once in `FamilyHugApp`.
@MainActor @Observable
final class AppEnvironment {
    let session = AppSession()
    /// Server client (OpenAPI under /v1). `live` is true everywhere except DEBUG with `-fhDemo` (in-memory demo data).
    let api = APIClient()
    let live = APIConfig.live
    /// False when the build has no (valid) server address (Release without FH_API_BASE_URL): the app shows a blocking screen.
    let configured = APIConfig.configured
    /// A deep link (widget, notification) waiting for the shell to open it.
    var pendingLink: (tab: Tab, route: Route?)?
    let checkIn: CheckInRepository
    let auth = AuthStore()
    let setup = SetupStore()
    let family = FamilyStore()
    let members = MembersStore()
    let schedules = SchedulesStore()
    let activity = ActivityStore()
    let settings = SettingsStore()
    let subscription = SubscriptionStore()
    let popups = PopupCenter()
    let language = LanguageStore()
    init(checkIn: CheckInRepository? = nil) {
        self.checkIn = checkIn ?? Self.defaultCheckIn(api)
        let session = self.session
        // Session revoked or expired on the server: back to sign-in.
        let popups = self.popups
        Task { await api.setSignedOutHandler { Task { @MainActor in session.signOut(); popups.show(.sessionExpired) } } }
        if live { attachLive() }
        #if DEBUG
        if !live { seedDemo() }
        #endif
    }

    private static func defaultCheckIn(_ api: APIClient) -> CheckInRepository {
        #if DEBUG
        if !APIConfig.live { return InMemoryCheckInRepository() }
        #endif
        return HTTPCheckInRepository(api: api)
    }

    #if DEBUG
    /// `-fhDemo` only: fills the stores with the demo family. Release and live DEBUG never call this.
    private func seedDemo() {
        auth.seedDemo()
        members.seedDemo()
        schedules.seedDemo()
        activity.seedDemo()
        family.demoData = true
        subscription.apply(["plan": "free", "status": "active", "max_families": 1, "max_members": 2, "history_days": 30])   // demo plan
    }
    #endif

    /// Server mode: give every store the client, once, at launch.
    private func attachLive() {
        auth.attach(api: api, session: session)
        setup.attach(api: api, session: session)
        members.attach(api: api, session: session)
        family.attach(api: api, live: true)
        schedules.attach(api: api, live: true)
        activity.attach(api: api, live: true)
        settings.attach(api: api)
        subscription.attach(api: api, live: true)
        // The dashboard's Remind goes through the Members service (POST /families/{fid}/members/{mid}/remind).
        family.remoteRemind = { [members] id in await members.remind(id) == nil }
    }
}

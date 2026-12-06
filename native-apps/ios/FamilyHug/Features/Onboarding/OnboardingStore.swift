import Foundation

/// Whether the user has seen or skipped the intro. Native key: this app is a separate target (bundle id vn.familyhug.native),
/// so there is no old Flutter value to migrate. If it ever replaces the Flutter app under one bundle id, the Flutter plugin
/// stored the flag as "flutter.fh.onboarded" in standard UserDefaults: add a one-time read of that key in `seen`.
protocol OnboardingStore {
    var seen: Bool { get set }
}

struct UserDefaultsOnboardingStore: OnboardingStore {
    private let defaults: UserDefaults
    private static let key = "fh.onboarded"
    init(defaults: UserDefaults = .standard) { self.defaults = defaults }
    var seen: Bool {
        get { defaults.bool(forKey: Self.key) }
        set { defaults.set(newValue, forKey: Self.key) }
    }
}

/// App entry flow: splash, then intro (new user) or welcome (already seen). Session and deep links keep priority
/// over this in the full app; here the flow ends at `.app`.
enum EntryRoute: Equatable { case splash, intro(Int), welcome, app }

struct EntryFlow {
    /// A signed-in user never sees the intro again (session first), then the saved flag decides.
    static func afterSplash(store: OnboardingStore, signedIn: Bool = false) -> EntryRoute {
        signedIn ? .app : (store.seen ? .welcome : .intro(1))
    }

    /// Continue moves to the next step; on the last step it is "Bắt đầu".
    static func next(from step: Int, store: inout OnboardingStore) -> EntryRoute {
        if step >= OnboardingStep.all.count { store.seen = true; return .welcome }
        return .intro(step + 1)
    }

    /// Skip from any step.
    static func skip(store: inout OnboardingStore) -> EntryRoute { store.seen = true; return .welcome }
}

struct OnboardingStep: Identifiable {
    let id: Int
    let image: String
    let title: String
    let text: String
    let button: String

    static let all: [OnboardingStep] = [
        .init(id: 1, image: "OnbFamily", title: tr("whole_family_close_together"),
              text: tr("create_family_group_and"), button: tr("continue")),
        .init(id: 2, image: "OnbCheckIn", title: tr("one_tap_is_enough"),
              text: tr("at_set_time_tap"), button: tr("continue")),
        // SOS here is a signal to chosen relatives, not to emergency services (see Emergency screen: call 115 is separate).
        .init(id: 3, image: "OnbSupport", title: tr("ask_for_help_when"),
              text: tr("send_sos_signal_to"), button: tr("get_started")),
    ]
}

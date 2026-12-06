import SwiftUI
import Observation

/// Every popup the app raises on its own (not a form validation line). One place, one look.
enum AppPopup: Identifiable, Equatable {
    case planLimit(String)                // what is full, in words
    case sessionExpired
    case offline
    case serverError(String)
    case message(title: String, text: String)

    var id: String {
        switch self {
        case .planLimit: "plan"
        case .sessionExpired: "session"
        case .offline: "offline"
        case .serverError: "server"
        case .message(let t, _): "msg-\(t)"
        }
    }
}

@MainActor @Observable
final class PopupCenter {
    var current: AppPopup?
    func show(_ p: AppPopup) { current = p }
    /// Turns a failed API call into the right popup (limit, expired session, offline) or nil when the screen shows it inline.
    func report(_ e: Error) {
        if e is NetworkError { current = .offline }
        else if let a = e as? APIError {
            switch a.kind {
            case .planLimitReached: current = .planLimit(PlanLimitText.text(a.details))
            case .unauthorized, .refreshTokenReused: current = .sessionExpired
            default: current = .serverError(APIText.message(e))
            }
        }
    }
}

/// Alert and paywall sheet for [PopupCenter.current].
struct PopupHost: ViewModifier {
    @Environment(AppEnvironment.self) private var env

    func body(content: Content) -> some View {
        let p = env.popups
        content
            .alert(title(p.current), isPresented: Binding(get: { alertShown }, set: { if !$0 { p.current = nil } })) {
                Button("close", role: .cancel) {}
            } message: { Text(text(p.current)) }
            .sheet(isPresented: Binding(get: { if case .planLimit = p.current { true } else { false } }, set: { if !$0 { p.current = nil } })) {
                PlanLimitSheet(detail: { if case .planLimit(let d) = p.current { d } else { "" } }())
                    .environment(env).presentationDetents([.medium])
            }
    }

    private var alertShown: Bool {
        switch env.popups.current { case .none, .planLimit: false; default: true }
    }
    private func title(_ p: AppPopup?) -> String {
        switch p {
        case .sessionExpired: tr("session_expired")
        case .offline: tr("no_connection")
        case .serverError: tr("something_went_wrong")
        case .message(let t, _): L(t)
        default: ""
        }
    }
    private func text(_ p: AppPopup?) -> String {
        switch p {
        case .sessionExpired: tr("for_safety_please_sign")
        case .offline: tr("check_network_and_try")
        case .serverError(let m): L(m)
        case .message(_, let t): L(t)
        default: ""
        }
    }
}
extension View { func popupHost() -> some View { modifier(PopupHost()) } }

/// Shown when a plan limit stops an action: what is full, and the way to Family Plus.
struct PlanLimitSheet: View {
    let detail: String
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @AccessibilityFocusState private var titleFocused: Bool

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.3.fill").font(.system(size: 40)).foregroundStyle(Brand.primary).accessibilityHidden(true)
            Text("plan_limit_reached").font(.title2.weight(.bold)).multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader).accessibilityFocused($titleFocused)
            Text(detail.isEmpty ? tr("your_plan_has_reached") : L(detail))
                .font(.body).foregroundStyle(Brand.inkSecondary).multilineTextAlignment(.center)
            Button("see_family_plus") { dismiss(); env.pendingLink = (.settings, .subscription) }.buttonStyle(PrimaryButtonStyle())
            Button("later") { dismiss() }.buttonStyle(SecondaryButtonStyle())
        }
        .padding(24).frame(maxWidth: 560).background(Brand.page)
        .task {   // focus goes to the title, so the first thing heard is what happened
            A11y.screenChanged()
            try? await Task.sleep(for: .milliseconds(400)); titleFocused = true
        }
    }
}

enum ErrorKind: String, CaseIterable {
    case offline, serverDown, forbidden, notFound, sessionExpired, notConfigured
    var symbol: String {
        switch self { case .offline: "wifi.slash"; case .notConfigured: "gearshape.trianglebadge.exclamationmark"; case .serverDown: "exclamationmark.icloud"; case .forbidden: "lock"; case .notFound: "questionmark.folder"; case .sessionExpired: "person.crop.circle.badge.exclamationmark" }
    }
    var title: String {
        switch self {
        case .offline: tr("no_connection")
        case .serverDown: tr("server_is_busy")
        case .forbidden: tr("you_do_not_have")
        case .notFound: tr("not_found")
        case .sessionExpired: tr("session_expired")
        case .notConfigured: tr("server_not_configured")
        }
    }
    var text: String {
        switch self {
        case .offline: tr("check_network_and_try_again")
        case .serverDown: tr("it_is_not_your")
        case .forbidden: tr("your_role_cannot_do")
        case .notFound: tr("this_item_was_deleted")
        case .sessionExpired: tr("for_safety_please_sign")
        case .notConfigured: tr("server_not_configured_text")
        }
    }
    var action: String {
        switch self { case .offline, .serverDown: tr("try_again"); case .sessionExpired: tr("sign_in_again"); default: tr("go_back") }
    }
}

/// Full-screen error state (a list or detail that could not load). One look for every failure.
struct ErrorStateView: View {
    let kind: ErrorKind
    var onAction: () -> Void = {}
    @AccessibilityFocusState private var titleFocused: Bool
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: kind.symbol).font(.system(size: 44)).foregroundStyle(Brand.inkSecondary).accessibilityHidden(true)
            Text(kind.title).font(.title3.weight(.bold)).foregroundStyle(Brand.ink)
                .accessibilityAddTraits(.isHeader).accessibilityFocused($titleFocused)
            Text(kind.text).font(.body).foregroundStyle(Brand.inkSecondary).multilineTextAlignment(.center)
            if kind != .notConfigured {   // nothing the person can tap: the build has no server address
                Button(kind.action, action: onAction).buttonStyle(PrimaryButtonStyle()).frame(maxWidth: 280).padding(.top, 8)
            }
        }
        .padding(32).frame(maxWidth: .infinity, maxHeight: .infinity).background(Brand.page)
        .accessibilityElement(children: .contain)
        .task { try? await Task.sleep(for: .milliseconds(400)); titleFocused = true }   // title first, then the text, then the button
    }
}

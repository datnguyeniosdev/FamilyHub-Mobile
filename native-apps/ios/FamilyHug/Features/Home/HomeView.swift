import SwiftUI
import Observation

/// Help (SOS): one tap, in place. Never queued and never replayed later: offline or failed says to call directly.
@MainActor @Observable
final class HelpModel {
    enum State: Equatable { case idle, sending, sent(Date), failed }
    private(set) var state: State = .idle
    private var sos: SOSAPI?
    #if DEBUG
    /// Demo stand-in (DEBUG `-fhDemo` and tests): without a client the request is faked after `latency`.
    var offline = false
    var demo = false
    private let latency: Duration
    #endif
    /// Server request and its honest status line (live only).
    private(set) var requestId: String?
    private(set) var statusLine: String?
    private(set) var suggestCall = false
    /// What the server last said (live only), and when this device first saw it acknowledged (for the Live Activity).
    private(set) var sosState: SosState?
    private var ackAt: Date?
    #if DEBUG
    init(latency: Duration = .milliseconds(600), demo: Bool = false) { self.latency = latency; self.demo = demo }
    #else
    init() {}
    #endif

    /// Live mode: talk to the server. Idempotent; the view calls it again right before a send.
    func attach(api: APIClient?) { if let api, sos == nil { sos = SOSAPI(api: api) } }

    func send() async {
        guard state == .idle || state == .failed else { return }   // single flight, and once sent stays sent
        state = .sending
        if let sos {
            do {
                let r = try await sos.send()        // never queued or replayed: a failure says call directly
                requestId = r.id; state = .sent(r.createdAt)
                LiveActivityManager.shared.startHelp(requestId: r.id, sentAt: r.createdAt)   // only now: the server accepted it
            } catch { state = .failed }
            return
        }
        #if DEBUG
        if demo {
            try? await Task.sleep(for: latency)
            state = offline ? .failed : .sent(Date())
            return
        }
        #endif
        state = .failed   // no server client: never "sent"
    }

    /// Polls while the request is open; stops when it is closed or the screen goes away.
    func pollStatus() async {
        while requestId != nil, !Task.isCancelled {
            if await !refreshStatus() { break }
            try? await Task.sleep(for: .seconds(10))
        }
    }

    /// Asks the server how the request is going. Returns false when it is closed (stop polling).
    func refreshStatus() async -> Bool {
        guard let sos, let id = requestId else { return true }
        guard let s = try? await sos.status(id) else {
            await LiveActivityManager.shared.updateHelp(.failedToUpdate)   // says so instead of showing old news as current
            return true
        }
        statusLine = s.label; suggestCall = s.suggestCall; sosState = s.state
        if s.state == .acknowledged { ackAt = ackAt ?? Date() }
        let phase = LiveActivityMapping.helpPhase(s.state, now: ackAt ?? Date())
        if s.open { await LiveActivityManager.shared.updateHelp(phase) } else { await LiveActivityManager.shared.endHelp(phase) }
        return s.open
    }
}

extension HelpModel {
    /// One place that decides whether a model may fake a send: only DEBUG `-fhDemo`.
    static func make() -> HelpModel {
        #if DEBUG
        HelpModel(demo: !APIConfig.live)
        #else
        HelpModel()
        #endif
    }
}

/// E01 Member Home (Standard), E02 Senior, E03 Kids: ONE layout, the style only changes sizes and wording.
///   greeting · the question · the check-in button · Call | Help
/// Check-in, Call and Help finish in place in every style. No tab bar for Senior and Kids (Shell).
struct HomeView: View {
    let repo: CheckInRepository
    @State private var model: CheckInViewModel
    @State private var help = HelpModel.make()
    @Environment(\.uiStyle) private var style
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router

    init(repo: CheckInRepository) {
        self.repo = repo
        #if DEBUG
        let m = CheckInViewModel(id: APIConfig.live ? "next" : "oc-demo", repo: repo)
        #else
        let m = CheckInViewModel(id: "next", repo: repo)   // replaced by the server's next occurrence (followsNext)
        #endif
        m.followsNext = true
        _model = State(initialValue: m)
    }

    var body: some View {
        let name = env.session.displayName
        // Who to call: the person's own first saved number (Settings > Contacts). None = the "add a number" state.
        let contact = env.settings.primary
        GeometryReader { geo in
          // Short windows (landscape, open Duo): the button gives way before anything is pushed off screen, and the page
          // scrolls if it still does not fit (large text).
          ScrollView {
            VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading) {
                    Text("good_morning").font(style == .senior ? .title3 : .body).foregroundStyle(Brand.inkSecondary)
                    Text(style == .kids ? tr("hi_value", name) : name)
                        .font(style == .senior ? .system(size: 40, weight: .bold) : .largeTitle.weight(.bold)).foregroundStyle(Brand.ink)
                }
                .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)   // greeting then name, read as one heading
                Spacer()
                HeaderActions()
            }
            .padding(.horizontal, 24).padding(.top, 8)
            CheckInContent(model: model, prepare: { if env.live { model.attach(HTTPCheckInRepository(api: env.api)) } },
                           maxDiameter: max(200, geo.size.height - style.primaryHeight - (geo.size.width < 500 ? 380 : 330)),
                           compact: geo.size.width < 500)   // narrow: the question and the name wrap to two lines; never below 200 so the words fit
            }
            .frame(maxWidth: .infinity, minHeight: max(0, geo.size.height - style.primaryHeight - 40))   // leaves room for the pinned Call/Help row
          }
          .scrollBounceBehavior(.basedOnSize)
          .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack(spacing: 12) {
                QuietAction(title: contact.map { tr("call_value", $0.name) } ?? tr("add_number"), symbol: "phone", tint: Brand.success, height: style.primaryHeight,
                            hint: contact == nil ? "" : tr("a11y_double_tap_to_start")) {
                    if let c = contact { if let u = Dialer.url(c.phone) { openURL(u) } }   // the dialer; never claims it connected
                    else { router.push(.contacts) }                                          // no number yet: go and add one
                }
                QuietAction(title: helpTitle, symbol: helpSymbol, tint: Brand.emergency, height: style.primaryHeight, sub: helpSub,
                            a11yLabel: tr("need_help"), a11yValue: HomeA11y.helpValue(help.state, status: help.statusLine),
                            hint: HomeA11y.helpHint(help.state)) {
                    Task { if env.live { help.attach(api: env.api) }; await help.send() }
                }
                .accessibilityAddTraits(.updatesFrequently)
            }
            .padding(.horizontal, 24).padding(.bottom, 16).padding(.top, 8).background(Brand.page)
            .task {
                if env.live { help.attach(api: env.api) }
            }
            .task(id: help.requestId) {
                // Honest status under the button while the request is open; stops when closed or the screen goes away.
                await help.pollStatus()
            }
          }
        }
        .background(Brand.page)
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: help.state) { _, st in if let t = HomeA11y.helpAnnouncement(st) { A11y.announce(t) } }
        // Widgets show what the app knows, only after the server said so (the state comes from the view model).
        .onChange(of: model.state) { _, st in WidgetPublisher.publishCheckIn(model.occurrence, state: st, hideSensitive: false); syncCheckInCard() }
        .onChange(of: model.occurrence?.id) { _, _ in WidgetPublisher.publishCheckIn(model.occurrence, state: model.state, hideSensitive: false); syncCheckInCard() }
        .onChange(of: scenePhase) { _, p in if p == .active { syncCheckInCard() } }
        .onAppear {
            WidgetPublisher.publishCall(name: contact?.name ?? "", phone: contact?.phone ?? "")   // empty = "add a number"
            let me = env.session
            WidgetPublisher.publishRecent(env.activity.visible(familyId: me.familyId, userId: me.userId, role: me.role).prefix(3).map {
                ActivityLine(text: describe($0, name: env.activity.name($0.memberId, me: me.displayName)).title, time: FHTime.hm($0.at))
            })
        }
    }

    /// Live Activity for the pending check-in: follows the view model's state (app active only; the server cannot start one).
    private func syncCheckInCard() {
        guard scenePhase == .active, let o = model.occurrence else { return }
        let m = LiveActivityMapping.checkInPhase(model.state)
        Task { await LiveActivityManager.shared.syncCheckIn(occurrenceId: o.id, question: L(o.question), phase: m?.phase, ending: m?.ending ?? false) }
    }

    private var helpTitle: String {
        switch help.state {
        case .idle: tr("need_help")
        case .sending: tr("sending_progress")
        case .sent: style == .kids ? tr("reported") : tr("family_notified")
        case .failed: tr("could_not_send")
        }
    }
    private var helpSub: String? {
        switch help.state {
        case .sent(let at): help.statusLine.map { L($0) } ?? tr("at_value", familyHM(at))
        case .failed: tr("call_directly_or_tap")
        default: nil
        }
    }
    private var helpSymbol: String { if case .sent = help.state { "checkmark" } else { "light.beacon.max" } }
}

struct QuietAction: View {
    let title: String, symbol: String, tint: Color, height: CGFloat
    var sub: String? = nil
    /// VoiceOver: label = what the button is, value = its state, hint = what a tap does. Default: the visible title.
    var a11yLabel: String? = nil
    var a11yValue = ""
    var hint = ""
    let action: () -> Void
    @Environment(\.uiStyle) private var style
    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Label(title, systemImage: symbol).font(style == .senior ? .title3.weight(.bold) : .headline)
                if let sub { Text(sub).font(.caption) }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: height)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(a11yLabel ?? title).accessibilityValue(a11yValue).accessibilityHint(hint)
        .foregroundStyle(tint)
        // A rounded rectangle, not a capsule: at Senior height (76+) a capsule turns into a blob.
        .background(tint.opacity(0.16), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(tint.opacity(0.35)))
    }
}

/// Spoken text for the Help button, in the app language (unit tested).
enum HomeA11y {
    static func helpValue(_ s: HelpModel.State, status: String?) -> String {
        switch s {
        case .idle: ""
        case .sending: tr("sending")
        case .sent: status.map { tr("family_told_value", L($0)) } ?? tr("family_notified")
        case .failed: tr("could_not_send")
        }
    }
    static func helpHint(_ s: HelpModel.State) -> String {
        switch s {
        case .idle: tr("double_tap_to_tell_your")
        case .failed: tr("call_directly_or_double")
        default: ""
        }
    }
    /// Spoken when Help changes in place. Returns the Vietnamese key (A11y.announce translates it).
    static func helpAnnouncement(_ s: HelpModel.State) -> String? {
        switch s {
        case .idle: nil
        case .sending: tr("sending_your_request_for")
        case .sent: tr("your_family_has_been")
        case .failed: tr("could_not_send_please")
        }
    }
}

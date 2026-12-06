import SwiftUI

enum Tab: String, Hashable, Identifiable {
    case home, schedules, family, history, settings
    var id: String { rawValue }
    var title: String {
        switch self {
        case .home: tr("nav_home")
        case .schedules: tr("routines")
        case .family: tr("family")
        case .history: tr("history")
        case .settings: tr("settings_title")
        }
    }
    var symbol: String {
        switch self {
        case .home: "house"
        case .schedules: "calendar"
        case .family: "person.2"
        case .history: "clock"
        case .settings: "person"
        }
    }
    /// Caregiver side: Home / Routines / Family / Settings. Members: Home / History / Settings.
    static func tabs(for role: UserRole) -> [Tab] {
        role.seesFamily ? [.home, .schedules, .family, .settings] : [.home, .history, .settings]
    }
}

/// Entry flow around the main shell: splash, intro, welcome and sign-in, family setup, then the app.
struct RootView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.scenePhase) private var scenePhase
    @State private var store: OnboardingStore
    @State private var route: EntryRoute = .splash
    private var holdSplash = false   // test hook: stay on the splash for a screenshot

    init(store: OnboardingStore = UserDefaultsOnboardingStore()) {
        _store = State(initialValue: store)
        // Test hook: `-fhRoute intro2` etc. opens a screen directly for screenshots. Debug builds only.
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-fhRoute"), i + 1 < args.count {
            switch args[i + 1] {
            case "intro1": _route = State(initialValue: .intro(1))
            case "intro2": _route = State(initialValue: .intro(2))
            case "intro3": _route = State(initialValue: .intro(3))
            case "welcome": _route = State(initialValue: .welcome)
            case "app": _route = State(initialValue: .app)
            case "splash": holdSplash = true
            default: break
            }
        }
        #endif
    }

    var body: some View {
        Group {
            if !env.configured {
                // Release without a server address: nothing to show, nothing to fake.
                ErrorStateView(kind: .notConfigured)
            } else {
            switch route {
            case .splash:
                SplashView().task {
                    try? await Task.sleep(for: .milliseconds(900))
                    if holdSplash { return }
                    route = EntryFlow.afterSplash(store: store, signedIn: env.session.signedIn)
                }
            case .intro(let n):
                GeometryReader { geo in
                    if geo.size.width >= wideAuthMinWidth {
                        // Wide: the intro is the left pane next to sign-in, so the step-by-step screens are skipped.
                        Color.clear.onAppear { route = EntryFlow.skip(store: &store) }
                    } else {
                        OnboardingStepView(step: OnboardingStep.all[n - 1],
                                           onNext: { route = EntryFlow.next(from: n, store: &store) },
                                           onSkip: { route = EntryFlow.skip(store: &store) })
                    }
                }
            case .welcome, .app:
                Gate()
            }
            }
        }
        .environment(\.uiStyle, env.session.style)
        // Senior reads about 22 pt body, Kids 19 pt: at least this size, still growing with the system text size.
        .dynamicTypeSize(env.session.style == .senior ? .xxLarge... : env.session.style == .kids ? .xLarge... : .xSmall...)
        .fhSettings(env.settings)   // text size, reduced motion and appearance, app-wide
        .environment(\.locale, env.language.locale)
        .id(env.language.code)       // a language change redraws everything, so run-time strings follow too
        .debugOverlayIfNeeded()
        .popupHost()
        .onOpenURL { url in env.pendingLink = DeepLink.route(for: url) }
        .onChange(of: scenePhase) { _, p in if p == .active { Task { await sendWidgetConfirm() } } }
        .task { await sendWidgetConfirm() }
        .task(id: env.session.signedIn) {   // plan and limits, and who we are, from the account
            if env.session.signedIn { await env.subscription.refresh(); await env.auth.refreshMe(session: env.session) }
        }
        .onChange(of: env.session.signedIn) { _, signedIn in if !signedIn { WidgetPublisher.clear(); env.subscription.clear() } }
    }
}

extension RootView {
    /// A tap on the widget left an occurrence id. Send it now with the normal repository (same id, so a repeat is harmless)
    /// and publish the real result: the widget never shows "confirmed" before the server accepted.
    @MainActor func sendWidgetConfirm() async {
        guard env.session.signedIn, let id = WidgetPublisher.takePendingConfirm() else { return }
        let repo: CheckInRepository = env.live ? HTTPCheckInRepository(api: env.api) : env.checkIn
        do {
            let at = try await repo.confirm(id)
            WidgetPublisher.publishCheckIn(try? await repo.fetch(id), state: .confirmed(at))
        } catch RepositoryError.expired {
            WidgetPublisher.publishCheckIn(try? await repo.fetch(id), state: .expired)
        } catch RepositoryError.offline {
            WidgetPublisher.publishCheckIn(try? await repo.fetch(id), state: .queued)
        } catch {
            WidgetPublisher.publishCheckIn(try? await repo.fetch(id), state: .failed)
        }
    }
}

/// Session decides: not signed in -> welcome and sign-in; no family yet -> setup; else the app.
struct Gate: View {
    @Environment(AppEnvironment.self) private var env
    var body: some View {
        if !env.session.signedIn { AuthLayout { AuthStack() } }
        else if !env.session.hasFamily { SetupStack() }
        else { MainShell() }
    }
}

struct AuthStack: View {
    @State private var router = Router()
    var body: some View {
        NavigationStack(path: $router.path) {
            WelcomeView(onRegister: { router.push(.register) }, onLogin: { router.push(.login) }, onCode: { router.push(.codeLogin) })
                .navigationDestination(for: Route.self) { RouteView(route: $0) }
        }
        .environment(router)
        .debugNav(router)
        .onAppear { debugOpen(router) }
    }
}

struct SetupStack: View {
    @State private var router = Router()
    var body: some View {
        NavigationStack(path: $router.path) {
            SetupStartView().navigationDestination(for: Route.self) { RouteView(route: $0) }
        }
        .environment(router)
        .debugNav(router)
        .onAppear { debugOpen(router) }
    }
}

/// Compact: bottom tab bar (Standard style only). Wide (iPad, open Duo, open fold, Mac): sidebar and detail.
/// Senior and Kids have no bar: fewer targets, fewer mistakes. Each tab keeps its own navigation history.
struct MainShell: View {
    @Environment(AppEnvironment.self) private var env
    @State private var selection: Tab = .home
    @State private var routers: [Tab: Router] = Dictionary(uniqueKeysWithValues: [Tab.home, .schedules, .family, .history, .settings].map { ($0, Router()) })
    @State private var masterRouters: [Tab: Router] = Dictionary(uniqueKeysWithValues: [Tab.home, .schedules, .family, .history, .settings].map { ($0, Router()) })

    var body: some View {
        let tabs = Tab.tabs(for: env.session.role)
        GeometryReader { geo in
            if geo.size.width >= 700 {
                // Wide (iPad, open Duo, open fold, Mac): master on the left, detail on the right, in every style. A tap in the
                // master shows its screen in the detail pane; nothing is stretched to the full window.
                if env.session.style == .standard {
                    // A slim rail on the left (always visible: the master screens hide the system bar), then master | detail.
                    split(selection, rail: TabRail(tabs: tabs, selection: $selection))
                } else {
                    split(.home, rail: nil)
                }
            } else if env.session.style != .standard {
                stack(.home)
            } else {
                TabView(selection: $selection) {
                    ForEach(tabs) { t in stack(t).tabItem { Label(L(t.title), systemImage: t.symbol) }.tag(t) }
                }
                .tint(Brand.primary)
            }
        }
        .onChange(of: env.session.role) { selection = .home }
        .onChange(of: env.pendingLink?.tab) { _, _ in openPendingLink() }
        .onAppear { openPendingLink() }
        .debugTabSwitch($selection)
        .onAppear { debugOpen(routers[.home]!) }
    }

    /// A widget or notification link: switch to its tab and push its screen, once.
    private func openPendingLink() {
        guard let link = env.pendingLink else { return }
        env.pendingLink = nil
        selection = link.tab
        if let r = link.route { routers[link.tab]?.push(r) }
    }

    private func stack(_ t: Tab) -> some View {
        let router = routers[t]!
        return NavigationStack(path: Binding(get: { router.path }, set: { router.path = $0 })) {
            root(t)
                .navigationDestination(for: Route.self) { RouteView(route: $0) }
        }
        .id(t)
        .environment(router)
        .debugNav(router, active: env.session.style != .standard ? t == .home : t == selection)
    }

    /// Master | detail for one tab. The master is the tab's root screen; everything it opens appears in the detail stack.
    private func split(_ t: Tab, rail: TabRail?) -> some View {
        let router = routers[t]!                      // owns the detail pane
        let master = masterRouters[t]!                // a push from the master replaces the detail content
        master.replaceTarget = router
        router.isDetail = true
        return GeometryReader { geo in
            // Two screens, like the open Duo: the window is cut in two equal halves at the hinge (the middle of the window; the
            // OS-reported hinge when there is one). Left half = rail + master, right half = detail. Nothing is stretched across.
            let cut = hingeCut(width: geo.size.width, insets: geo.safeAreaInsets)
            HStack(spacing: 0) {
                HStack(spacing: 0) {
                    if let rail { rail; Divider() }
                    NavigationStack { root(t) }.environment(master)
                }
                .frame(width: cut.left)
                Rectangle().fill(Brand.ink.opacity(0.08)).frame(width: max(1, cut.gap))
                NavigationStack(path: Binding(get: { router.path }, set: { router.path = $0 })) {
                    // The chosen screen IS the pane's root: changing the choice swaps the content, nothing is pushed.
                    Group {
                        if let r = router.selected { RouteView(route: r).id(r) } else { detailRoot(t) }
                    }
                    .navigationDestination(for: Route.self) { RouteView(route: $0) }
                }
                .environment(router)
                .debugNav(router, active: true)
                // The detail pane changes without a navigation: tell VoiceOver the screen changed (rule 8).
                .onChange(of: router.selected) { _, _ in A11y.screenChanged() }
            }
        }
        .id(t)
    }

    /// Where the two halves meet: the middle of the window. (iOS gives SwiftUI no hinge geometry; on the Duo the hinge is the middle.)
    /// The physical screen includes the side safe areas (the Duo's inner-landscape right band), so the middle is measured over
    /// the whole screen, then shifted into the safe area.
    private func hingeCut(width: CGFloat, insets: EdgeInsets) -> (left: CGFloat, gap: CGFloat) {
        (max(300, (width + insets.leading + insets.trailing) / 2 - insets.leading), 1)
    }

    /// What the detail pane shows before the user picks something: a real screen, never a placeholder. It is the most useful
    /// item of that tab (most overdue person, first routine, first member...), and it changes as soon as something is chosen.
    @ViewBuilder private func detailRoot(_ t: Tab) -> some View {
        switch t {
        case .home where !env.session.role.seesFamily: HistoryView()
        case .home:
            let o = env.family.overview(env.session.familyId)
            if let m = o.overdueSorted.first ?? o.members.first { MemberStatusView(id: m.id, embedded: true).id(m.id) } else { calmDetail }
        case .schedules:
            if let s = env.schedules.items.first { ScheduleDetailView(id: s.id, embedded: true).id(s.id) } else { calmDetail }
        case .family:
            if let m = env.members.members(of: env.session.familyId).first { MemberSettingsView(id: m.id, embedded: true).id(m.id) } else { calmDetail }
        case .history: HistoryView()
        case .settings: ProfileEditView()
        }
    }

    /// Only when the list itself is empty (a brand-new family): the app mark and one line, not a "choose something" prompt.
    private var calmDetail: some View {
        VStack(spacing: 14) {
            Image("Logo").resizable().scaledToFit().frame(width: 96, height: 96)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous)).accessibilityHidden(true)
            Text("Family Hug").font(.title2.weight(.bold)).foregroundStyle(Brand.primary).accessibilityAddTraits(.isHeader)
            Text("add_relatives_and_routines").font(.subheadline).foregroundStyle(Brand.inkSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity).background(Brand.page)
    }

    @ViewBuilder private func root(_ t: Tab) -> some View {
        switch t {
        case .home: env.session.role.seesFamily ? AnyView(AdminHomeView()) : AnyView(HomeView(repo: env.checkIn))
        case .schedules: SchedulesListView()
        case .family: MembersListView()
        case .history: HistoryView()
        case .settings: ProfileView()
        }
    }
}

/// Vertical tab rail for wide windows: icon over label. Senior and Kids have no tabs, so they never get it.
struct TabRail: View {
    let tabs: [Tab]
    @Binding var selection: Tab
    @ScaledMetric(relativeTo: .caption2) private var cell = 72   // the rail grows with the text size
    var body: some View {
        VStack(spacing: 8) {
            ForEach(tabs) { t in
                Button { selection = t } label: {
                    VStack(spacing: 4) {
                        Image(systemName: selection == t ? t.symbol + ".fill" : t.symbol).font(.title3)
                        Text(L(t.title)).font(.caption2.weight(.semibold)).lineLimit(2).multilineTextAlignment(.center)
                    }
                    .foregroundStyle(selection == t ? Brand.primary : Brand.inkSecondary)
                    .frame(width: cell, height: cell * 0.9)
                    .background(selection == t ? Brand.primary.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .accessibilityLabel(L(t.title))
                .accessibilityIdentifier("tab-\(t.rawValue)")
                .accessibilityAddTraits(selection == t ? [.isButton, .isSelected] : .isButton)
            }
            Spacer()
        }
        .accessibilityElement(children: .contain).accessibilityLabel(tr("a11y_main_sections"))
        .padding(.top, 12).padding(.horizontal, 6)
        .frame(width: cell + 12).background(Brand.surface)
    }
}

/// Debug-only: push the screen named by `-fhOpen` once, so any screen can be opened for a screenshot.
@MainActor private var didOpen = false
@MainActor func debugOpen(_ router: Router) {
    #if DEBUG
    guard !didOpen, let r = Route.launchRoute else { return }
    didOpen = true
    router.push(r)
    #endif
}

extension View {
    /// Debug button and panel in debug builds only.
    @ViewBuilder func debugOverlayIfNeeded() -> some View {
        #if DEBUG
        self.debugOverlay()
        #else
        self
        #endif
    }
    @ViewBuilder func debugNav(_ router: Router, active: Bool = true) -> some View {
        #if DEBUG
        self.debugNavigation(router, active: active)
        #else
        self
        #endif
    }
}

#if DEBUG
extension View {
    /// Lets the debug panel switch tabs.
    func debugTabSwitch(_ selection: Binding<Tab>) -> some View {
        onChange(of: DebugNav.shared.tab) { _, t in
            guard let t else { return }
            selection.wrappedValue = t
            DebugNav.shared.tab = nil
        }
    }
}
#else
extension View { func debugTabSwitch(_ selection: Binding<Tab>) -> some View { self } }
#endif

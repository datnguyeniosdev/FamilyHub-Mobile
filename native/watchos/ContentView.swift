import SwiftUI

struct ContentView: View {
    @EnvironmentObject var link: PhoneLink
    @Environment(\.isLuminanceReduced) private var dimmed

    var body: some View {
        if let s = link.state, s.signedIn {
            let str = Strings(lang: s.lang)
            // locked => hide question, names and phone on a glance (always-on dim state)
            let masked = s.locked && dimmed
            TabView {
                CheckInView(state: s, masked: masked).tag(0)
                HelpView(state: s, masked: masked).tag(1)
                if s.seesFamily, let f = s.family {
                    FamilyOverviewView(family: f, state: s, masked: masked).tag(2)
                }
            }
            .tabViewStyle(.verticalPage)
            .navigationTitle(masked ? str.private_ : str.checkinTitle)
            .onAppear { link.refresh() }
        } else {
            let sys = Locale.current.language.languageCode?.identifier ?? "vi"
            let str = Strings(lang: link.state?.lang ?? sys)
            VStack(spacing: 8) {
                Image(systemName: "iphone").font(.title2).foregroundStyle(Theme.primary)
                Text(str.openOnPhone).font(.headline).multilineTextAlignment(.center)
                    .minimumScaleFactor(0.7)
            }
            .padding()
            .accessibilityElement(children: .combine)
        }
    }
}

/// Shown when the phone's state is older than 15 minutes. Never present stale data as live.
struct StaleBadge: View {
    let state: WatchState
    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { ctx in
            if state.isStale(ctx.date) {
                let str = Strings(lang: state.lang)
                let t = state.updated?.formatted(date: .omitted, time: .shortened)
                Label(t.map { "\(str.stale) · \(str.updatedAt($0))" } ?? str.stale, systemImage: "exclamationmark.circle")
                    .font(.footnote.weight(.semibold)).minimumScaleFactor(0.6).lineLimit(2)
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Capsule().fill(Theme.warning))
                    .accessibilityLabel(str.stale)
            }
        }
    }
}

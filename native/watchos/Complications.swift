import SwiftUI
import WidgetKit

// Watch complications: state + time only, never names or the question (they sit on a locked glance).
// Needs WatchState.swift, Theme.swift, Strings.swift in the widget target. PhoneLink writes the JSON.

struct HugEntry: TimelineEntry {
    let date: Date
    let signedIn: Bool
    let lang: String
    let state: CheckState?
    let time: String?
    let stale: Bool
}

struct HugProvider: TimelineProvider {
    private func load() -> HugEntry {
        let d = UserDefaults(suiteName: "group.vn.familyhug.shared")
        guard let j = d?.string(forKey: "json"), let s = WatchState.decode(j), s.signedIn else {
            return HugEntry(date: Date(), signedIn: false, lang: "vi", state: nil, time: nil, stale: false)
        }
        return HugEntry(date: Date(), signedIn: true, lang: s.lang, state: s.checkIn?.state,
                        time: Iso.hhmm(s.checkIn?.confirmedAt), stale: s.isStale())
    }
    func placeholder(in context: Context) -> HugEntry {
        HugEntry(date: Date(), signedIn: true, lang: "vi", state: .pending, time: nil, stale: false)
    }
    func getSnapshot(in context: Context, completion: @escaping (HugEntry) -> Void) { completion(load()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<HugEntry>) -> Void) {
        // Refresh in 15 min so a state that became stale is shown as stale.
        completion(Timeline(entries: [load()], policy: .after(Date().addingTimeInterval(15 * 60))))
    }
}

struct HugComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let e: HugEntry

    private var str: Strings { Strings(lang: e.lang) }
    private var icon: String { !e.signedIn ? "iphone" : e.stale ? "exclamationmark.circle" : (e.state?.icon ?? "heart") }
    private var text: String {
        if !e.signedIn { return str.openOnPhone }
        guard let s = e.state else { return str.noRequest }
        if e.stale { return str.stale }
        let l = str.label(s, action: nil)
        return e.time.map { "\(l) \($0)" } ?? l
    }

    var body: some View {
        switch family {
        case .accessoryInline:
            Label(text, systemImage: icon)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Label("Family Hug", systemImage: "heart.fill").font(.caption.weight(.semibold))
                Text(text).font(.headline.weight(.semibold)).minimumScaleFactor(0.6).lineLimit(2)
            }.frame(maxWidth: .infinity, alignment: .leading)
        default:
            ZStack { AccessoryWidgetBackground(); Image(systemName: icon).font(.title3.weight(.semibold)) }
        }
    }
}

struct HugComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "vn.familyhug.watch.checkin", provider: HugProvider()) { e in
            HugComplicationView(e: e).containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Family Hug")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

// The widget target owns @main. The app target must NOT define WIDGET_EXTENSION.
#if WIDGET_EXTENSION
@main
struct FamilyHugWatchWidgets: WidgetBundle {
    var body: some Widget { HugComplication() }
}
#endif

// Providers, widget configurations and the bundle. The views live in Shared/ (the app's DEBUG gallery draws the same ones).
// Data comes from WidgetPublisher through the App Group. Refresh is best-effort (OS budget): the app pushes updates, and a
// second timeline entry at the stale boundary makes every widget flip to "stale" by itself when no refresh arrives.
import SwiftUI
import WidgetKit

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> WidgetEntry {
        #if DEBUG
        WidgetEntry.sample()
        #else
        WidgetEntry(date: .now)
        #endif
    }
    func getSnapshot(in context: Context, completion: @escaping (WidgetEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : WidgetEntry.load())
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<WidgetEntry>) -> Void) {
        let now = WidgetEntry.load()
        var entries = [now]
        for u in [now.updatedAt, now.familyUpdatedAt].compactMap({ $0 }) where now.date.timeIntervalSince(u) <= WidgetRules.staleAfter {
            var later = now
            later.date = u.addingTimeInterval(WidgetRules.staleAfter + 1)
            entries.append(later)
        }
        entries.sort { $0.date < $1.date }
        completion(Timeline(entries: entries, policy: .after(.now.addingTimeInterval(15 * 60))))
    }
}

/// Reads the family WidgetKit gives this render and hands it to the shared view.
struct Adaptive<Content: View>: View {
    @Environment(\.widgetFamily) private var family
    let build: (WidgetFamily) -> Content
    var body: some View { build(family) }
}

struct QuickCheckInWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "QuickCheckInWidget", provider: Provider()) { e in Adaptive { CheckInWidgetView(e: e, family: $0) } }
            .configurationDisplayName("widget_checkin_name").description("widget_checkin_desc")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}
struct FamilyOverviewWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FamilyOverviewWidget", provider: Provider()) { e in Adaptive { OverviewWidgetView(e: e, family: $0) } }
            .configurationDisplayName("widget_overview_name").description("widget_overview_desc")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryInline])
    }
}
struct NextScheduleWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NextScheduleWidget", provider: Provider()) { e in Adaptive { ScheduleWidgetView(e: e, family: $0) } }
            .configurationDisplayName("widget_schedule_name").description("widget_schedule_desc")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}
struct EmergencyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "EmergencyWidget", provider: Provider()) { _ in HelpWidgetView(family: .systemSmall) }
            .configurationDisplayName("widget_help_name").description("widget_help_desc")
            .supportedFamilies([.systemSmall])
    }
}
struct FamilyCallWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FamilyCallWidget", provider: Provider()) { e in CallWidgetView(e: e, family: .systemSmall) }
            .configurationDisplayName("widget_call_name").description("widget_call_desc")
            .supportedFamilies([.systemSmall])
    }
}

@main
struct FamilyHugWidgets: WidgetBundle {
    var body: some Widget {
        QuickCheckInWidget()
        FamilyOverviewWidget()
        NextScheduleWidget()
        EmergencyWidget()
        FamilyCallWidget()
        HelpRequestLiveActivity()
        CheckInDueLiveActivity()
    }
}

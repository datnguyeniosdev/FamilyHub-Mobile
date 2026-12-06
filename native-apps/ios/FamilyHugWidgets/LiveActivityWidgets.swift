// The two Live Activities. App-driven only: the server has no APNs yet, so there is no remote start or update.
// Every card shows "Updated at HH:mm" and turns stale after the `staleDate` the app sets.
import ActivityKit
import SwiftUI
import WidgetKit

struct HelpRequestLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: HelpRequestAttributes.self) { context in
            HelpLockCard(attributes: context.attributes, state: context.state, stale: context.isStale)
                .activityBackgroundTint(Brand.page)
                .activitySystemActionForegroundColor(Brand.ink)
                .widgetURL(WidgetLink.help)
        } dynamicIsland: { context in
            let p = context.state.phase
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: HelpPresentation.symbol(p)).font(.title2).foregroundStyle(HelpPresentation.color(p))
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(HelpPresentation.headline(p, showNames: true)).font(.headline).lineLimit(2)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(W.time(context.state.updatedAt)).font(.caption).foregroundStyle(.secondary)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if HelpPresentation.showsCall115(p) { Label(W.t("activity_call_115"), systemImage: "phone.fill").font(.subheadline.weight(.semibold)) }
                    else if let d = HelpPresentation.detail(p) { Text(d).font(.subheadline) }
                }
            } compactLeading: {
                Image(systemName: HelpPresentation.symbol(p)).foregroundStyle(HelpPresentation.color(p))
            } compactTrailing: {
                Text(HelpPresentation.islandShort(p)).font(.caption2).lineLimit(1)
            } minimal: {
                Image(systemName: HelpPresentation.symbol(p)).foregroundStyle(HelpPresentation.color(p))
            }
            .widgetURL(WidgetLink.help)
        }
    }
}

struct CheckInDueLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CheckInDueAttributes.self) { context in
            CheckInLockCard(attributes: context.attributes, state: context.state, stale: context.isStale)
                .activityBackgroundTint(Brand.page)
                .activitySystemActionForegroundColor(Brand.ink)
                .widgetURL(WidgetLink.checkIn(context.attributes.occurrenceId))
        } dynamicIsland: { context in
            let p = context.state.phase
            let url = WidgetLink.checkIn(context.attributes.occurrenceId)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: CheckInPresentation.symbol(p)).font(.title2).foregroundStyle(Brand.primary)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(CheckInPresentation.title(context.attributes, showNames: true)).font(.headline).lineLimit(2)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(W.time(context.state.updatedAt)).font(.caption).foregroundStyle(.secondary)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Label(CheckInPresentation.line(p), systemImage: CheckInPresentation.symbol(p)).font(.subheadline)
                }
            } compactLeading: {
                Image(systemName: CheckInPresentation.symbol(p)).foregroundStyle(Brand.primary)
            } compactTrailing: {
                Text(CheckInPresentation.islandShort(p)).font(.caption2).lineLimit(1)
            } minimal: {
                Image(systemName: CheckInPresentation.symbol(p)).foregroundStyle(Brand.primary)
            }
            .widgetURL(url)
        }
    }
}

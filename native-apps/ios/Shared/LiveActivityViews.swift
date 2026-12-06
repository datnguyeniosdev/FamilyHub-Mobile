// Lock Screen cards and Dynamic Island pieces of the two Live Activities. Compiled into the extension AND the app (gallery).
// Text is resolved here, in the extension process, with `W` (the user's chosen language from the App Group).
#if canImport(ActivityKit)
import SwiftUI
import ActivityKit

// MARK: Help request

enum HelpPresentation {
    static func headline(_ p: HelpRequestAttributes.Phase, showNames: Bool) -> String {
        switch p {
        case .sent: W.t("activity_help_sent")
        case .acknowledged(let by, _):
            if showNames, let by, !by.isEmpty { W.t("activity_help_ack_by_value", by) } else { W.t("activity_help_ack") }
        case .resolved: W.t("activity_help_resolved")
        case .cancelled: W.t("activity_help_cancelled")
        case .failedToUpdate: W.t("activity_help_failed_update")
        }
    }
    static func detail(_ p: HelpRequestAttributes.Phase) -> String? {
        switch p {
        case .sent: W.t("activity_help_waiting")
        case .acknowledged(_, let at): W.t("activity_help_ack_at_value", W.time(at))
        case .failedToUpdate: W.t("activity_help_last_known")
        case .resolved, .cancelled: nil
        }
    }
    /// What to do: shown while the request is open. The app never calls emergency services for anyone.
    static func showsCall115(_ p: HelpRequestAttributes.Phase) -> Bool {
        switch p { case .resolved, .cancelled: false; default: true }
    }
    static func symbol(_ p: HelpRequestAttributes.Phase) -> String {
        switch p {
        case .sent: "light.beacon.max.fill"
        case .acknowledged, .resolved: "checkmark.circle.fill"
        case .cancelled: "xmark.circle.fill"
        case .failedToUpdate: "exclamationmark.triangle.fill"
        }
    }
    /// Red while it still needs someone; green once someone received it or it was handled; grey when cancelled.
    static func color(_ p: HelpRequestAttributes.Phase) -> Color {
        switch p {
        case .sent, .failedToUpdate: Brand.emergency
        case .acknowledged, .resolved: Brand.success
        case .cancelled: Brand.inkSecondary
        }
    }
    static func islandShort(_ p: HelpRequestAttributes.Phase) -> String {
        switch p {
        case .sent: W.t("activity_island_sent")
        case .acknowledged: W.t("activity_island_ack")
        case .resolved: W.t("activity_island_done")
        case .cancelled: W.t("activity_island_cancelled")
        case .failedToUpdate: W.t("activity_island_unknown")
        }
    }
}

struct HelpLockCard: View {
    let attributes: HelpRequestAttributes
    let state: HelpRequestAttributes.ContentState
    var stale = false
    @Environment(\.redactionReasons) private var redaction
    private var showNames: Bool { !redaction.contains(.privacy) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: HelpPresentation.symbol(state.phase)).font(.title2).foregroundStyle(HelpPresentation.color(state.phase)).widgetAccentable()
                VStack(alignment: .leading, spacing: 2) {
                    Text(W.t("activity_help_title")).font(.caption).foregroundStyle(.secondary)
                    Text(HelpPresentation.headline(state.phase, showNames: showNames)).font(.headline).lineLimit(2).privacySensitive()
                }
            }
            if let d = HelpPresentation.detail(state.phase) { Text(d).font(.subheadline) }
            if HelpPresentation.showsCall115(state.phase) {
                Label(W.t("activity_call_115"), systemImage: "phone.fill").font(.subheadline.weight(.semibold))
            }
            UpdatedLine(at: state.updatedAt, stale: stale)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// "Updated at 08:05" always; "may be out of date" once the system marks the activity stale.
struct UpdatedLine: View {
    let at: Date
    let stale: Bool
    var body: some View {
        Group {
            if stale { Label(W.t("activity_updated_stale_value", W.time(at)), systemImage: "clock.badge.exclamationmark") }
            else { Text(W.t("activity_updated_at_value", W.time(at))) }
        }
        .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
    }
}

// MARK: Check-in due

enum CheckInPresentation {
    static func line(_ p: CheckInDueAttributes.Phase) -> String {
        switch p {
        case .due(let until): until.map { W.t("activity_due_until_value", W.time($0)) } ?? W.t("activity_due")
        case .sending: W.t("activity_sending")
        case .confirmed(let at): W.t("activity_confirmed_at_value", W.time(at))
        case .queued: W.t("activity_queued")
        case .expired: W.t("activity_expired")
        }
    }
    static func symbol(_ p: CheckInDueAttributes.Phase) -> String {
        switch p {
        case .due: "heart.fill"
        case .sending: "arrow.up.circle.fill"
        case .confirmed: "checkmark.circle.fill"
        case .queued: "wifi.slash"
        case .expired: "xmark.circle.fill"
        }
    }
    static func islandShort(_ p: CheckInDueAttributes.Phase) -> String {
        switch p {
        case .due: W.t("widget_confirm")
        case .sending: W.t("activity_island_sending")
        case .confirmed: W.t("activity_island_done")
        case .queued: W.t("activity_island_queued")
        case .expired: W.t("activity_island_expired")
        }
    }
    static func title(_ a: CheckInDueAttributes, showNames: Bool) -> String {
        showNames && !a.question.isEmpty ? a.question : W.t("widget_time_to_check_in")
    }
}

struct CheckInLockCard: View {
    let attributes: CheckInDueAttributes
    let state: CheckInDueAttributes.ContentState
    var stale = false
    @Environment(\.redactionReasons) private var redaction
    private var showNames: Bool { !redaction.contains(.privacy) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(CheckInPresentation.title(attributes, showNames: showNames)).font(.headline).lineLimit(3).privacySensitive()
            Label(CheckInPresentation.line(state.phase), systemImage: CheckInPresentation.symbol(state.phase))
                .font(.subheadline).foregroundStyle(Brand.primary).widgetAccentable()
            UpdatedLine(at: state.updatedAt, stale: stale)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
#endif

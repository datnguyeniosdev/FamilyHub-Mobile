// Every widget view (W01-W05, Home Screen and Lock Screen families). Compiled into the extension AND the app, so the DEBUG
// gallery draws exactly what the widgets draw.
//
// Honest by construction (docs/rules.md R2, spec F06/F10):
//  - Nothing here says "confirmed" by itself: it is shown only when the app wrote `confirmed` after the SERVER accepted.
//  - A tap on the check-in button only records the request ("waiting"); the app sends it the next time it runs.
//  - Older than 15 minutes (or never written): the widget says so and offers no button.
//  - Locked / privacy redaction / `hideSensitive`: no names, questions or recipients, only generic text and counts.
//  - The Help widget opens the app. It never sends.
import AppIntents
import SwiftUI
import WidgetKit

/// Tap on the check-in button. It does NOT confirm anything: it records the request, shows "waiting", and the app sends it.
struct ConfirmIntent: AppIntent {
    static var title: LocalizedStringResource = "widget_confirm"
    /// On a locked device the system asks to unlock first.
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    @Parameter(title: "Occurrence") var occurrenceId: String
    init() {}
    init(occurrenceId: String) { self.occurrenceId = occurrenceId }

    func perform() async throws -> some IntentResult {
        let g = WidgetGroup.store
        g?.set(occurrenceId, forKey: "pendingConfirmId")
        g?.set("queued", forKey: "checkInState")   // "waiting for the app", never "confirmed"
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

extension WidgetFamily {
    var isAccessory: Bool { self == .accessoryCircular || self == .accessoryRectangular || self == .accessoryInline }
}

private let staleColor = Color(light: 0x9A5B00, dark: 0xF6C85F)
private let sosRed = Color(hex: 0xC92D2D)

/// Background, deep link and nothing else: the one place the container rules live.
private struct WidgetShell: ViewModifier {
    let family: WidgetFamily
    var tint: Color? = nil
    let url: URL?
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: family.isAccessory ? nil : .infinity, maxHeight: family.isAccessory ? nil : .infinity, alignment: .topLeading)
            .widgetURL(url)
            .containerBackground(for: .widget) { tint ?? (family.isAccessory ? Color.clear : Brand.page) }
    }
}
private extension View {
    func shell(_ family: WidgetFamily, tint: Color? = nil, url: URL?) -> some View { modifier(WidgetShell(family: family, tint: tint, url: url)) }
}

/// "Updated at 08:05", or the stale warning, or "no data". Icon + text, never colour alone.
struct FooterLine: View {
    let updated: Date?
    let stale: Bool
    var body: some View {
        Group {
            if let d = updated {
                if stale { Label(W.t("widget_stale_updated_at", W.time(d)), systemImage: "clock.badge.exclamationmark").foregroundStyle(staleColor) }
                else { Text(W.t("widget_updated_at", W.time(d))).foregroundStyle(.secondary) }
            } else { Text(W.t("widget_no_data")).foregroundStyle(.secondary) }
        }
        .font(.caption2).lineLimit(1).minimumScaleFactor(0.8)
    }
}

private struct StatusRow: View {
    let text: String, icon: String, color: Color
    var body: some View {
        Label(text, systemImage: icon).font(.subheadline).foregroundStyle(color).lineLimit(3)
            .accessibilityElement(children: .combine)
    }
}

// MARK: W01 Quick check-in

struct CheckInWidgetView: View {
    let e: WidgetEntry
    let family: WidgetFamily
    @Environment(\.redactionReasons) private var redaction

    private var locked: Bool { WidgetRules.hidesDetail(hideSensitive: e.hideSensitive, privacy: redaction.contains(.privacy)) }
    private var kind: WidgetRules.CheckIn { e.checkIn() }
    private var time: String { e.confirmedAt.map(W.time) ?? "" }

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular: circular
            case .accessoryRectangular: rectangular
            case .accessoryInline: inline
            default: home
            }
        }
        .shell(family, url: WidgetLink.checkIn(e.occurrenceId))   // every state opens the focused screen; never claims anything
    }

    /// Text, icon and colour for every state except "pending" (which has the button). nil = pending.
    private var status: (text: String, icon: String, color: Color)? {
        switch kind {
        case .none: (W.t("widget_no_request"), "moon.zzz.fill", Color.secondary)
        case .stale: (W.t("widget_stale_open_app"), "clock.badge.exclamationmark", staleColor)
        case .pending: nil
        case .queued: (W.t("widget_queued"), "wifi.slash", staleColor)
        case .confirmed: (time.isEmpty ? W.t("widget_confirmed") : W.t("widget_confirmed_at", time), "checkmark.circle.fill", Brand.success)
        case .failed: (W.t("widget_failed"), "exclamationmark.triangle.fill", Brand.emergency)
        case .notDue: (e.dueLabel.isEmpty ? W.t("widget_not_due") : W.t("widget_not_due_at", e.dueLabel), "clock.fill", Color.secondary)
        case .expired: (W.t("widget_expired"), "xmark.circle.fill", Color.secondary)
        case .other: (W.t("widget_open_app"), "arrow.up.right.square", Color.secondary)
        }
    }
    private var title: String { locked || kind == .none ? W.t("widget_time_to_check_in") : e.question }

    // Home Screen
    private var home: some View {
        let large = family == .systemLarge
        return VStack(alignment: .leading, spacing: large ? 12 : 8) {
            Text(title).font(large ? .title3.weight(.bold) : .headline).foregroundStyle(Brand.ink)
                .lineLimit(family == .systemSmall ? 3 : 2).privacySensitive()
            action
            if large { largeExtras }
            Spacer(minLength: 0)
            FooterLine(updated: e.updatedAt, stale: e.checkInStale())
        }
    }

    @ViewBuilder private var action: some View {
        if kind == .pending, let id = e.occurrenceId {
            Button(intent: ConfirmIntent(occurrenceId: id)) {
                Label(locked || e.actionLabel.isEmpty ? W.t("widget_confirm") : e.actionLabel, systemImage: "heart.fill")
                    .font(.headline).foregroundStyle(Brand.onPrimary).lineLimit(1).minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, minHeight: family == .systemLarge ? 64 : 44)
                    .background(Brand.primary, in: Capsule())
            }
            .buttonStyle(.plain).widgetAccentable()
        } else if let s = status {
            StatusRow(text: s.text, icon: s.icon, color: s.color).frame(minHeight: family == .systemLarge ? 64 : 0, alignment: .leading)
        }
    }

    @ViewBuilder private var largeExtras: some View {
        if !locked, !e.recipients.isEmpty {
            Label(W.t("widget_recipients_value", e.recipients.joined(separator: ", ")), systemImage: "person.2.fill")
                .font(.subheadline).foregroundStyle(Brand.inkSecondary).lineLimit(1).privacySensitive()
        }
        if let at = e.confirmedAt {
            Label(W.t("widget_last_confirmed_value", W.time(at)), systemImage: "checkmark.circle")
                .font(.subheadline).foregroundStyle(Brand.inkSecondary).lineLimit(1)
        }
        Divider()
        Text(W.t("widget_recent_activity")).font(.caption.weight(.semibold)).foregroundStyle(Brand.inkSecondary)
        if locked {
            Text(W.t("widget_unlock_to_see")).font(.subheadline).foregroundStyle(Brand.inkSecondary)
        } else if e.activity.isEmpty {
            Text(W.t("widget_no_activity")).font(.subheadline).foregroundStyle(Brand.inkSecondary)
        } else {
            ForEach(Array(e.activity.prefix(3).enumerated()), id: \.offset) { _, a in
                HStack {
                    Text(a.text).lineLimit(1).privacySensitive()
                    Spacer(minLength: 4)
                    Text(a.time).foregroundStyle(Brand.inkSecondary)
                }.font(.subheadline)
            }
        }
    }

    // Lock Screen
    private var ringIcon: String {
        switch kind {
        case .pending: "heart.fill"
        case .confirmed: "checkmark"
        case .queued: "wifi.slash"
        case .failed: "exclamationmark.triangle.fill"
        case .stale: "clock.badge.exclamationmark"
        case .notDue: "clock.fill"
        case .expired: "xmark"
        case .none, .other: "moon.zzz.fill"
        }
    }
    /// One line of state; "pending" gets its own generic line (the question is private).
    private var line: String { status?.text ?? W.t("widget_not_confirmed_yet") }

    private var circular: some View {
        Gauge(value: kind == .confirmed ? 1 : 0) { Image(systemName: "heart") } currentValueLabel: { Image(systemName: ringIcon) }
            .gaugeStyle(.accessoryCircularCapacity).widgetAccentable()
            .accessibilityLabel(Text(line))
    }
    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.headline).lineLimit(2).widgetAccentable().privacySensitive()
            Label(line, systemImage: ringIcon).font(.caption).lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    private var inline: some View {
        Label(kind == .pending ? W.t("widget_time_to_check_in") : line, systemImage: ringIcon)
    }
}

// MARK: W02 Family overview

struct OverviewWidgetView: View {
    let e: WidgetEntry
    let family: WidgetFamily
    @Environment(\.redactionReasons) private var redaction
    private var locked: Bool { WidgetRules.hidesDetail(hideSensitive: e.hideSensitive, privacy: redaction.contains(.privacy)) }
    private var stale: Bool { e.familyStale() }

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular: circular
            case .accessoryInline: inline
            case .systemMedium: medium
            case .systemLarge: large
            default: small
            }
        }
        .shell(family, url: e.overdue > 0 ? WidgetLink.overdue : WidgetLink.home)
    }

    private var name: String { locked || e.familyName.isEmpty ? "Family Hug" : e.familyName }   // brand name, not copy

    private var small: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(name).font(.caption.weight(.semibold)).foregroundStyle(Brand.inkSecondary).lineLimit(1).privacySensitive()
            Text("\(e.confirmed)/\(e.total)").font(.largeTitle.bold()).foregroundStyle(Brand.ink).widgetAccentable()
            Text(W.t("widget_done")).font(.caption).foregroundStyle(Brand.inkSecondary)
            Spacer(minLength: 0)
            overdueBadge
            FooterLine(updated: e.familyUpdatedAt, stale: stale)
        }
    }

    private var overdueBadge: some View {
        Label(W.t("widget_overdue_count_value", e.overdue), systemImage: e.overdue > 0 ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
            .font(.subheadline.weight(.semibold)).foregroundStyle(e.overdue > 0 ? Brand.emergency : Brand.success).lineLimit(1)
    }

    private var bar: some View {
        GeometryReader { g in
            let t = CGFloat(max(1, e.total))
            HStack(spacing: 2) {
                seg(Brand.success, CGFloat(e.confirmed), t, g.size.width)
                seg(Color(hex: 0xE0A100), CGFloat(e.pending), t, g.size.width)
                seg(Brand.emergency, CGFloat(e.overdue), t, g.size.width)
                if e.total == 0 { Capsule().fill(Brand.dotOff.opacity(0.4)) }
            }
        }
        .frame(height: 10).accessibilityHidden(true).widgetAccentable()
    }
    @ViewBuilder private func seg(_ c: Color, _ n: CGFloat, _ t: CGFloat, _ w: CGFloat) -> some View {
        if n > 0 { Capsule().fill(c).frame(width: max(6, (w - 4) * n / t)) }
    }

    private func stat(_ n: Int, _ key: String, _ color: Color, _ icon: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Image(systemName: icon).foregroundStyle(color)   // icon + text, never colour alone
            Text("\(n)").font(.title2.bold()).foregroundStyle(Brand.ink)
            Text(W.t(key)).font(.caption2).foregroundStyle(Brand.inkSecondary).lineLimit(1).minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(Text("\(W.t(key)): \(n)"))
    }
    private var stats: some View {
        HStack(spacing: 14) {
            stat(e.confirmed, "widget_confirmed", Brand.success, "checkmark.circle.fill")
            stat(e.pending, "widget_waiting", Color(hex: 0xE0A100), "clock.fill")
            stat(e.overdue, "widget_overdue", Brand.emergency, "exclamationmark.triangle.fill")
        }
    }

    private var medium: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(name).font(.headline).foregroundStyle(Brand.ink).lineLimit(1).privacySensitive()
                Spacer()
                Text(W.t("widget_done_of_value", e.confirmed, e.total)).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.inkSecondary)
            }
            bar
            stats
            overdueNames
            Spacer(minLength: 0)
            FooterLine(updated: e.familyUpdatedAt, stale: stale)
        }
    }

    /// Medium: who is overdue, one line, most overdue first (names hidden while locked).
    @ViewBuilder private var overdueNames: some View {
        if e.overdue == 0 {
            Label(W.t("widget_nobody_overdue"), systemImage: "checkmark.circle.fill").font(.caption).foregroundStyle(Brand.success)
        } else if locked {
            Label(W.t("widget_unlock_to_see"), systemImage: "lock.fill").font(.caption).foregroundStyle(Brand.inkSecondary)
        } else if let top = e.overdueList.first {
            let lv = WidgetLevel(minutes: top.minutes)
            HStack(spacing: 4) {
                Image(systemName: lv.symbol).foregroundStyle(lv.color)
                Text(e.overdueList.prefix(2).map(\.name).joined(separator: ", ") + (e.overdueList.count > 2 ? " +\(e.overdueList.count - 2)" : ""))
                    .lineLimit(1).privacySensitive()
                Text("· " + W.t(lv.key)).foregroundStyle(Brand.inkSecondary)
            }.font(.caption)
        }
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(name).font(.title3.weight(.bold)).foregroundStyle(Brand.ink).lineLimit(1).privacySensitive()
                Spacer()
                Text(W.t("widget_done_of_value", e.confirmed, e.total)).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.inkSecondary)
            }
            bar
            stats
            Divider()
            Text(W.t("widget_overdue_list")).font(.caption.weight(.semibold)).foregroundStyle(Brand.inkSecondary)
            if e.overdue == 0 {
                Label(W.t("widget_nobody_overdue"), systemImage: "checkmark.circle.fill").font(.subheadline).foregroundStyle(Brand.success)
            } else if locked {
                Label(W.t("widget_unlock_to_see"), systemImage: "lock.fill").font(.subheadline).foregroundStyle(Brand.inkSecondary)
            } else {
                ForEach(Array(e.overdueList.prefix(4).enumerated()), id: \.offset) { _, o in overdueRow(o) }
            }
            Spacer(minLength: 0)
            FooterLine(updated: e.familyUpdatedAt, stale: stale)
        }
    }

    /// Level icon follows severity (heavy red, medium amber, light grey) and the WORD says it too.
    private func overdueRow(_ o: OverdueItem) -> some View {
        let lv = WidgetLevel(minutes: o.minutes)
        return HStack(spacing: 8) {
            Image(systemName: lv.symbol).foregroundStyle(lv.color).frame(width: 22)
            Text(o.name).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.ink).lineLimit(1).privacySensitive()
            Spacer(minLength: 4)
            Text("\(W.t(lv.key)) · \(W.minutes(o.minutes))").font(.caption).foregroundStyle(Brand.inkSecondary).lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }

    // Lock Screen
    private var circular: some View {
        Gauge(value: Double(min(e.overdue, max(1, e.total))), in: 0...Double(max(1, e.total))) { Image(systemName: "exclamationmark.triangle") } currentValueLabel: {
            if stale { Image(systemName: "clock.badge.exclamationmark") } else { Text("\(e.overdue)") }
        }
        .gaugeStyle(.accessoryCircular).widgetAccentable()
        .accessibilityLabel(Text(stale ? W.t("widget_stale_short") : W.t("widget_overdue_count_value", e.overdue)))
    }
    private var inline: some View {
        stale ? Label(W.t("widget_stale_short"), systemImage: "clock.badge.exclamationmark")
              : Label(W.t("widget_inline_overdue_value", e.overdue), systemImage: e.overdue > 0 ? "exclamationmark.triangle" : "checkmark.circle")
    }
}

// MARK: W03 Next schedule

struct ScheduleWidgetView: View {
    let e: WidgetEntry
    let family: WidgetFamily
    @Environment(\.redactionReasons) private var redaction
    private var locked: Bool { WidgetRules.hidesDetail(hideSensitive: e.hideSensitive, privacy: redaction.contains(.privacy)) }
    private var stale: Bool { e.familyStale() }

    var body: some View {
        Group {
            switch family {
            case .accessoryRectangular: rectangular
            case .systemMedium: medium
            default: small
            }
        }
        .shell(family, url: WidgetLink.schedules)
    }

    private func question(_ s: ScheduleItem) -> String { locked ? W.t("widget_routine_generic") : s.question }

    private var small: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(W.t("widget_schedule_name"), systemImage: "calendar").font(.caption).foregroundStyle(Brand.inkSecondary)
            if let s = e.schedules.first {
                Text(s.time).font(.largeTitle.bold()).foregroundStyle(Brand.primary).widgetAccentable()
                Text(question(s)).font(.subheadline).foregroundStyle(Brand.ink).lineLimit(3).privacySensitive(!locked)
            } else {
                Text("--:--").font(.largeTitle.bold()).foregroundStyle(Brand.inkSecondary)
                Text(W.t("widget_no_schedule")).font(.subheadline).foregroundStyle(Brand.inkSecondary)
            }
            Spacer(minLength: 0)
            FooterLine(updated: e.familyUpdatedAt, stale: stale)
        }
    }

    private var medium: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(W.t("widget_schedule_name"), systemImage: "calendar").font(.caption).foregroundStyle(Brand.inkSecondary)
            if e.schedules.isEmpty {
                Text(W.t("widget_no_schedule")).font(.subheadline).foregroundStyle(Brand.inkSecondary)
            } else {
                ForEach(Array(e.schedules.prefix(3).enumerated()), id: \.offset) { i, s in
                    HStack(spacing: 10) {
                        Text(s.time).font(i == 0 ? .title2.bold() : .headline).monospacedDigit()
                            .foregroundStyle(i == 0 ? Brand.primary : Brand.ink).frame(width: 64, alignment: .leading)
                        Text(question(s)).font(.subheadline).foregroundStyle(Brand.ink).lineLimit(1).privacySensitive(!locked)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            Spacer(minLength: 0)
            FooterLine(updated: e.familyUpdatedAt, stale: stale)
        }
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let s = e.schedules.first {
                Label(s.time, systemImage: "calendar").font(.headline).widgetAccentable()
                Text(question(s)).font(.caption).lineLimit(2).privacySensitive(!locked)
            } else {
                Label(W.t("widget_no_schedule"), systemImage: "calendar").font(.headline)
            }
            if stale { Label(W.t("widget_stale_short"), systemImage: "clock.badge.exclamationmark").font(.caption2) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: W04 Help (opens the app, never sends) and W05 Call

struct HelpWidgetView: View {
    let family: WidgetFamily
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "light.beacon.max.fill").font(.largeTitle)
            Text(W.t("widget_help_name")).font(.title3.bold())
            Text(W.t("widget_help_open")).font(.caption)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(W.t("widget_help_name")))
        .accessibilityHint(Text(W.t("widget_help_open")))
        .shell(family, tint: sosRed, url: WidgetLink.help)
    }
}

struct CallWidgetView: View {
    let e: WidgetEntry
    let family: WidgetFamily
    @Environment(\.redactionReasons) private var redaction
    private var locked: Bool { WidgetRules.hidesDetail(hideSensitive: e.hideSensitive, privacy: redaction.contains(.privacy)) }

    var body: some View {
        Group {
            if let url = WidgetLink.tel(e.callPhone) {
                Link(destination: url) {
                    VStack(spacing: 6) {
                        Image(systemName: "phone.fill").font(.largeTitle)
                        Text(locked || e.callName.isEmpty ? W.t("widget_call_name") : W.t("widget_call_value", e.callName))
                            .font(.headline).lineLimit(2).multilineTextAlignment(.center).privacySensitive(!locked)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "phone.badge.plus").font(.largeTitle)
                    Text(W.t("widget_call_add")).font(.caption).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .foregroundStyle(Brand.onPrimary)
        .shell(family, tint: Brand.primary, url: WidgetLink.home)
    }
}

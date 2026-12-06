// W01 Quick Check-in. Add as a "Widget Extension" target in Xcode (iOS 17+, App Intents).
// Shares data with Flutter through the App Group `group.vn.familyhug.family_hug` (written by home_widget).
//
// Honest by construction (spec F06/F10):
//  - The widget NEVER says "confirmed" by itself. "Confirmed" is shown only when the app wrote checkInState == confirmed
//    after the server accepted it. A tap leaves the occurrence id in the App Group ("waiting") and the app sends it
//    with the normal use case the next time it runs (same occurrence id => idempotent).
//  - Locked / redacted: no question text, and the button asks to unlock first.
//  - Stale (> 15 min since the app last wrote): no button, "open the app to refresh".
//  - Direct action is not promised on every device: the widget URL always opens the focused screen (F01) as the fallback.
// States: pending, queued (waiting), confirmed, failed, notDue, expired, none (no request), stale, locked.
// "sending" is not shown: a widget cannot observe the network call. Documented in docs/platforms.md.
import AppIntents
import SwiftUI
import WidgetKit

private let group = UserDefaults(suiteName: "group.vn.familyhug.family_hug")
private let staleAfter: TimeInterval = 15 * 60
private let teal = Color(red: 0, green: 0.357, blue: 0.333)
private let green = Color(red: 0.157, green: 0.463, blue: 0.31)

struct Entry: TimelineEntry {
    let date: Date
    let question: String
    let actionLabel: String
    let occurrenceId: String?
    let state: String          // pending | confirmed | alreadyConfirmed | queued | failed | notDue | expired | "" (none)
    let confirmedAt: Date?
    let dueLabel: String
    let updatedAt: Date?
    let hideSensitive: Bool

    var isStale: Bool {
        guard let updatedAt else { return true } // never written: treat as old, never as live
        return date.timeIntervalSince(updatedAt) > staleAfter
    }
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, question: "Hôm nay bà có khỏe không?", actionLabel: "Tôi vẫn khỏe", occurrenceId: nil, state: "pending",
              confirmedAt: nil, dueLabel: "", updatedAt: .now, hideSensitive: false)
    }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(load()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        // Refresh is best-effort (OS budget). The app also pushes updates via WidgetCenter. A second entry at the stale
        // boundary makes the widget flip to "stale" by itself even when no refresh arrives.
        let now = load()
        var entries = [now]
        if let u = now.updatedAt, now.date.timeIntervalSince(u) <= staleAfter {
            let at = u.addingTimeInterval(staleAfter + 1)
            entries.append(Entry(date: at, question: now.question, actionLabel: now.actionLabel, occurrenceId: now.occurrenceId,
                                 state: now.state, confirmedAt: now.confirmedAt, dueLabel: now.dueLabel, updatedAt: u,
                                 hideSensitive: now.hideSensitive))
        }
        completion(Timeline(entries: entries, policy: .after(.now.addingTimeInterval(15 * 60))))
    }
    private func load() -> Entry {
        let iso = ISO8601DateFormatter()
        func date(_ k: String) -> Date? { group?.string(forKey: k).flatMap { iso.date(from: $0) } }
        return Entry(
            date: .now,
            question: group?.string(forKey: "question") ?? "",
            actionLabel: group?.string(forKey: "actionLabel") ?? "Xác nhận",
            occurrenceId: group?.string(forKey: "occurrenceId").flatMap { $0.isEmpty ? nil : $0 }, // "" = not set
            state: group?.string(forKey: "checkInState") ?? "",
            confirmedAt: date("confirmedAt"),
            dueLabel: group?.string(forKey: "dueLabel") ?? "",
            updatedAt: date("updatedAt"),
            hideSensitive: group?.object(forKey: "hideSensitive") as? Bool ?? true // default: protect
        )
    }
}

/// Tap on the widget. It does NOT confirm anything: it records the request, shows "waiting", and the app sends it.
struct ConfirmIntent: AppIntent {
    static var title: LocalizedStringResource = "Xác nhận"
    /// On a locked device the system asks to unlock first (spec: native action may require unlock).
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    @Parameter(title: "Occurrence") var occurrenceId: String
    init() {}
    init(occurrenceId: String) { self.occurrenceId = occurrenceId }

    func perform() async throws -> some IntentResult {
        group?.set(occurrenceId, forKey: "pendingConfirmId")
        group?.set("queued", forKey: "checkInState") // "waiting for the app", never "confirmed"
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

struct QuickCheckInView: View {
    let e: Entry
    @Environment(\.redactionReasons) private var redaction

    private var locked: Bool { e.hideSensitive || redaction.contains(.privacy) }
    private var time: String { e.confirmedAt?.formatted(date: .omitted, time: .shortened) ?? "" }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(locked || e.state.isEmpty ? "Đến giờ xác nhận" : e.question).font(.headline).lineLimit(3)
            content
            Spacer(minLength: 0)
            footer
        }
        .containerBackground(.background, for: .widget)
        // Fallback for every state: open the focused screen. Never claims the action happened.
        .widgetURL(URL(string: "familyhug:///checkin/\(e.occurrenceId ?? "")"))
    }

    @ViewBuilder private var content: some View {
        if e.state.isEmpty || e.occurrenceId == nil {
            status("Không có yêu cầu", "moon.zzz.fill", .secondary)                       // none
        } else if e.isStale {
            status("Dữ liệu cũ. Mở ứng dụng để cập nhật.", "clock.badge.exclamationmark", .orange) // stale: no button
        } else {
            switch e.state {
            case "pending":
                if let id = e.occurrenceId {
                    Button(intent: ConfirmIntent(occurrenceId: id)) {
                        Label(locked ? "Xác nhận" : e.actionLabel, systemImage: "heart.fill")
                            .frame(maxWidth: .infinity).frame(minHeight: 44)
                    }.tint(teal)
                }
            case "queued":
                status("Chờ gửi. Mở ứng dụng để hoàn tất.", "wifi.slash", .orange)       // waiting / offline
            case "confirmed", "alreadyConfirmed":
                status(time.isEmpty ? "Đã xác nhận" : "Đã xác nhận lúc \(time)", "checkmark.circle.fill", green)
            case "failed":
                status("Chưa gửi được. Mở ứng dụng để thử lại.", "exclamationmark.triangle.fill", .red)
            case "notDue":
                status(e.dueLabel.isEmpty ? "Chưa đến giờ" : "Chưa đến giờ. Mở lúc \(e.dueLabel)", "clock.fill", .secondary)
            case "expired":
                status("Không còn cần nữa", "xmark.circle.fill", .secondary)
            default:
                status("Mở ứng dụng", "arrow.up.right.square", .secondary)
            }
        }
    }

    /// Icon + text, never colour alone.
    private func status(_ text: String, _ icon: String, _ color: Color) -> some View {
        Label(text, systemImage: icon).font(.subheadline).foregroundStyle(color).lineLimit(3)
            .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var footer: some View {
        if let u = e.updatedAt {
            Text("Cập nhật \(u.formatted(date: .omitted, time: .shortened))").font(.caption2).foregroundStyle(.secondary)
        } else {
            Text("Chưa có dữ liệu").font(.caption2).foregroundStyle(.secondary)
        }
    }
}

struct QuickCheckInWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "QuickCheckInWidget", provider: Provider()) { QuickCheckInView(e: $0) }
            .configurationDisplayName("Xác nhận nhanh")
            .description("Báo cho gia đình bằng một chạm. Trạng thái luôn lấy từ ứng dụng.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

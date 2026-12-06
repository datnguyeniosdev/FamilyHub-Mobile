// W02 Family Overview, W03 Next Schedule, W04 Emergency, W05 Family Call, plus the bundle that registers all five.
// Add to the same Widget Extension target as QuickCheckInWidget.swift. Data comes from HomeWidgetPublisher (App Group).
// Rules from the spec: show when the data was updated (widgets can be stale), protect sensitive text, never auto-send SOS.
import SwiftUI
import WidgetKit

private let store = UserDefaults(suiteName: "group.vn.familyhug.family_hug")

struct FamEntry: TimelineEntry {
    let date: Date
    let familyName: String
    let confirmed: Int
    let pending: Int
    let overdue: Int
    let nextTime: String
    let nextQuestion: String
    let callName: String
    let callPhone: String
    let updatedAt: Date?
}

struct FamProvider: TimelineProvider {
    func placeholder(in context: Context) -> FamEntry {
        FamEntry(date: .now, familyName: "Gia đình", confirmed: 3, pending: 1, overdue: 1, nextTime: "12:00", nextQuestion: "Đến giờ xác nhận", callName: "Hà", callPhone: "", updatedAt: .now)
    }
    func getSnapshot(in context: Context, completion: @escaping (FamEntry) -> Void) { completion(load()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<FamEntry>) -> Void) {
        completion(Timeline(entries: [load()], policy: .after(.now.addingTimeInterval(15 * 60)))) // best-effort refresh
    }
    private func load() -> FamEntry {
        let s = store
        let updated = (s?.string(forKey: "updatedAt")).flatMap { ISO8601DateFormatter().date(from: $0) }
        return FamEntry(
            date: .now,
            familyName: s?.string(forKey: "familyName") ?? "",
            confirmed: s?.integer(forKey: "confirmedCount") ?? 0,
            pending: s?.integer(forKey: "pendingCount") ?? 0,
            overdue: s?.integer(forKey: "overdueCount") ?? 0,
            nextTime: s?.string(forKey: "nextTime") ?? "",
            nextQuestion: s?.string(forKey: "nextQuestion") ?? "Đến giờ xác nhận",
            callName: s?.string(forKey: "callName") ?? "",
            callPhone: s?.string(forKey: "callPhone") ?? "",
            updatedAt: updated
        )
    }
}

private let teal = Color(red: 0, green: 0.357, blue: 0.333)
private let red = Color(red: 0.788, green: 0.176, blue: 0.176)

/// Shows when the data was written. Older than 15 minutes it says so with an icon and text: stale data must never look live.
private func updatedLabel(_ d: Date?) -> some View {
    Group {
        if let d {
            if Date.now.timeIntervalSince(d) > 15 * 60 {
                Label("Cũ · cập nhật \(d.formatted(date: .omitted, time: .shortened))", systemImage: "clock.badge.exclamationmark")
                    .foregroundStyle(.orange)
            } else {
                Text("Cập nhật \(d.formatted(date: .omitted, time: .shortened))").foregroundStyle(.secondary)
            }
        } else { Text("Chưa có dữ liệu").foregroundStyle(.secondary) }
    }.font(.caption2)
}

// W02
struct FamilyOverviewView: View {
    let e: FamEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(e.familyName.isEmpty ? "Family Hug" : e.familyName).font(.headline).lineLimit(1)
            HStack(spacing: 12) {
                stat("\(e.confirmed)", "Đã xác nhận", .green, "checkmark.circle.fill")
                stat("\(e.pending)", "Chờ", .orange, "clock.fill")
                stat("\(e.overdue)", "Quá hạn", red, "exclamationmark.triangle.fill")
            }
            Spacer(minLength: 0)
            updatedLabel(e.updatedAt)
        }
        .containerBackground(.background, for: .widget)
        .widgetURL(URL(string: "familyhug:///")) // opens D01 for admins
    }
    private func stat(_ n: String, _ label: String, _ c: Color, _ icon: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Image(systemName: icon).foregroundStyle(c) // icon + text, never colour alone
            Text(n).font(.title2.bold())
            Text(label).font(.caption2)
        }
    }
}

// W03
struct NextScheduleView: View {
    let e: FamEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label("Lịch tiếp theo", systemImage: "calendar").font(.caption).foregroundStyle(.secondary)
            Text(e.nextTime.isEmpty ? "--:--" : e.nextTime).font(.largeTitle.bold()).foregroundStyle(teal)
            Text(e.nextQuestion).font(.subheadline).lineLimit(2)
            Spacer(minLength: 0)
            updatedLabel(e.updatedAt)
        }
        .containerBackground(.background, for: .widget)
        .widgetURL(URL(string: "familyhug:///schedules"))
    }
}

// W04: opens the app on Home where the one-tap Cần giúp button lives. The widget itself never sends (spec: no accidental alert).
struct EmergencyView: View {
    let e: FamEntry
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "light.beacon.max.fill").font(.largeTitle)
            Text("Cần giúp").font(.title3.bold())
            Text("Mở để gửi").font(.caption)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .containerBackground(red, for: .widget)
        .widgetURL(URL(string: "familyhug:///"))
    }
}

// W05: opens the phone dialer for the primary emergency contact.
struct FamilyCallView: View {
    let e: FamEntry
    var body: some View {
        Group {
            if e.callPhone.isEmpty {
                VStack { Image(systemName: "phone.badge.plus"); Text("Thêm số để gọi").font(.caption) }
            } else {
                Link(destination: URL(string: "tel:\(e.callPhone)")!) {
                    VStack(spacing: 6) {
                        Image(systemName: "phone.fill").font(.largeTitle)
                        Text("Gọi \(e.callName)").font(.headline).lineLimit(1)
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .foregroundStyle(.white)
        .containerBackground(teal, for: .widget)
    }
}

struct FamilyOverviewWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FamilyOverviewWidget", provider: FamProvider()) { FamilyOverviewView(e: $0) }
            .configurationDisplayName("Tổng quan gia đình").supportedFamilies([.systemSmall, .systemMedium])
    }
}
struct NextScheduleWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NextScheduleWidget", provider: FamProvider()) { NextScheduleView(e: $0) }
            .configurationDisplayName("Lịch tiếp theo").supportedFamilies([.systemSmall, .systemMedium])
    }
}
struct EmergencyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "EmergencyWidget", provider: FamProvider()) { EmergencyView(e: $0) }
            .configurationDisplayName("Cần giúp").supportedFamilies([.systemSmall])
    }
}
struct FamilyCallWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FamilyCallWidget", provider: FamProvider()) { FamilyCallView(e: $0) }
            .configurationDisplayName("Gọi người thân").supportedFamilies([.systemSmall])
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
    }
}

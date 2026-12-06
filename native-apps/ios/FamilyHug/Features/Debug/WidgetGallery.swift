import SwiftUI
import WidgetKit
#if DEBUG
#if canImport(ActivityKit)
import ActivityKit
#endif

/// DEBUG gallery: every widget view at its real size, light and dark, and the Live Activity lock-screen card for every state.
/// All values are SAMPLES (the red "SAMPLE" tag), never read from the App Group. Not compiled into release builds.
/// `-fhGallery small|medium|large|lock|activity` opens a section (screenshots).
struct WidgetGalleryView: View {
    enum Section: String, CaseIterable, Identifiable { case small, medium, large, lock, activity; var id: String { rawValue } }
    @State private var section: Section = {
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "-fhGallery"), i + 1 < a.count, let s = Section(rawValue: a[i + 1]) { return s }
        return .small
    }()
    private let now = Date()

    var body: some View {
        VStack(spacing: 0) {
            Picker("Section", selection: $section) { ForEach(Section.allCases) { Text($0.rawValue).tag($0) } }
                .pickerStyle(.segmented).padding(.horizontal, 16).padding(.top, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("SAMPLE values. Debug builds only.").font(.caption.bold()).foregroundStyle(.red)
                    switch section {
                    case .small: small
                    case .medium: medium
                    case .large: large
                    case .lock: lock
                    case .activity: activities
                    }
                }.padding(16)
            }
        }
        .background(Brand.page)
        .navigationTitle("Widget gallery").navigationBarTitleDisplayMode(.inline)
    }

    // MARK: frames

    /// The widget draws its own container background (a no-op outside WidgetKit), so the frame supplies the page colour.
    private func widget<V: View>(_ label: String, _ w: CGFloat, _ h: CGFloat, schemes: [ColorScheme] = [.light, .dark], @ViewBuilder _ v: @escaping () -> V) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(label)  \(Int(w))x\(Int(h))").font(.caption2).foregroundStyle(.secondary)
            Group {
                (w > 200 ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))) {
                    ForEach(schemes, id: \.self) { scheme in
                        v().frame(width: w, height: h).padding(0)
                            .background(Brand.page)
                            .environment(\.colorScheme, scheme)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(.gray.opacity(0.4)))
                    }
                }
            }
        }
    }

    private func e(_ state: String = "pending", stale: Bool = false, hide: Bool = false) -> WidgetEntry { .sample(state: state, now: now, stale: stale, hide: hide) }

    // MARK: Home Screen

    private var small: some View {
        VStack(alignment: .leading, spacing: 18) {
            widget("W01 small, pending", 170, 170) { CheckInWidgetView(e: e(), family: .systemSmall).padding(16) }
            widget("W01 small, confirmed", 170, 170) { CheckInWidgetView(e: e("confirmed"), family: .systemSmall).padding(16) }
            widget("W01 small, stale", 170, 170) { CheckInWidgetView(e: e(stale: true), family: .systemSmall).padding(16) }
            widget("W02 small", 170, 170) { OverviewWidgetView(e: e(), family: .systemSmall).padding(16) }
            widget("W03 small", 170, 170) { ScheduleWidgetView(e: e(), family: .systemSmall).padding(16) }
            widget("W04 help (opens the app)", 170, 170) { HelpWidgetView(family: .systemSmall).padding(16).background(Color(hex: 0xC92D2D)) }
            widget("W05 call", 170, 170) { CallWidgetView(e: e(), family: .systemSmall).padding(16).background(Brand.primary) }
        }
    }
    private var medium: some View {
        VStack(alignment: .leading, spacing: 18) {
            widget("W01 medium, pending", 364, 170) { CheckInWidgetView(e: e(), family: .systemMedium).padding(16) }
            widget("W01 medium, queued", 364, 170, schemes: [.light]) { CheckInWidgetView(e: e("queued"), family: .systemMedium).padding(16) }
            widget("W02 medium", 364, 170) { OverviewWidgetView(e: e(), family: .systemMedium).padding(16) }
            widget("W03 medium", 364, 170, schemes: [.light]) { ScheduleWidgetView(e: e(), family: .systemMedium).padding(16) }
        }
    }
    private var large: some View {
        VStack(alignment: .leading, spacing: 18) {
            widget("W01 large, pending", 364, 382) { CheckInWidgetView(e: e(), family: .systemLarge).padding(16) }
            widget("W01 large, locked (redacted)", 364, 382, schemes: [.light]) { CheckInWidgetView(e: e(hide: true), family: .systemLarge).padding(16) }
            widget("W02 large", 364, 382) { OverviewWidgetView(e: e(), family: .systemLarge).padding(16) }
            widget("W02 large, locked", 364, 382, schemes: [.light]) { OverviewWidgetView(e: e(hide: true), family: .systemLarge).padding(16) }
        }
    }

    // MARK: Lock Screen (vibrant look: dark, text only)

    private func lockRow<V: View>(_ label: String, _ w: CGFloat, _ h: CGFloat, @ViewBuilder _ v: @escaping (Bool) -> V) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(label)  \(w == 0 ? "inline" : "\(Int(w))x\(Int(h))")").font(.caption2).foregroundStyle(.secondary)
            (w > 0 && w < 100 ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 8))) {
                ForEach([false, true], id: \.self) { locked in
                    VStack(spacing: 2) {
                        v(locked).frame(width: w == 0 ? 220 : w, height: h).padding(6)
                            .background(Color.black.opacity(0.8), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .environment(\.colorScheme, .dark)
                            .modifier(RedactIf(on: locked))
                        Text(locked ? "locked" : "unlocked").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var lock: some View {
        VStack(alignment: .leading, spacing: 14) {
            lockRow("W01 circular, pending", 76, 76) { _ in CheckInWidgetView(e: e(), family: .accessoryCircular) }
            lockRow("W01 circular, confirmed", 76, 76) { _ in CheckInWidgetView(e: e("confirmed"), family: .accessoryCircular) }
            lockRow("W02 circular (overdue gauge)", 76, 76) { _ in OverviewWidgetView(e: e(), family: .accessoryCircular) }
            lockRow("W01 rectangular, pending", 172, 76) { _ in CheckInWidgetView(e: e(), family: .accessoryRectangular) }
            lockRow("W01 rectangular, queued", 172, 76) { _ in CheckInWidgetView(e: e("queued"), family: .accessoryRectangular) }
            lockRow("W03 rectangular", 172, 76) { _ in ScheduleWidgetView(e: e(), family: .accessoryRectangular) }
            lockRow("W01 inline", 0, 22) { _ in CheckInWidgetView(e: e(), family: .accessoryInline) }
            lockRow("W02 inline", 0, 22) { _ in OverviewWidgetView(e: e(), family: .accessoryInline) }
            lockRow("W02 inline, stale", 0, 22) { _ in OverviewWidgetView(e: e(stale: true), family: .accessoryInline) }
        }
    }

    // MARK: Live Activities

    @ViewBuilder private var activities: some View {
        #if canImport(ActivityKit)
        let help: [(String, HelpRequestAttributes.Phase)] = [("Help: sent", .sent), ("Help: acknowledged", .acknowledged(by: nil, at: now)),
            ("Help: acknowledged by name", .acknowledged(by: "Mẹ Hà", at: now)), ("Help: resolved", .resolved), ("Help: cancelled", .cancelled), ("Help: failed to update", .failedToUpdate)]   // i18n:demo
        ForEach(help, id: \.0) { name, p in card(name) { HelpLockCard(attributes: HelpRequestAttributes(requestId: "r", sentAt: now), state: .init(phase: p, updatedAt: now.addingTimeInterval(-60))) } }
        card("Help: sent, STALE") { HelpLockCard(attributes: HelpRequestAttributes(requestId: "r", sentAt: now), state: .init(phase: .sent, updatedAt: now.addingTimeInterval(-3600)), stale: true) }
        let due: [(String, CheckInDueAttributes.Phase)] = [("Check-in: due", .due(until: nil)), ("Check-in: due until", .due(until: now.addingTimeInterval(1800))),
            ("Check-in: sending", .sending), ("Check-in: confirmed", .confirmed(at: now)), ("Check-in: queued", .queued), ("Check-in: expired", .expired)]
        ForEach(due, id: \.0) { name, p in card(name) { CheckInLockCard(attributes: CheckInDueAttributes(occurrenceId: "oc", question: "Hôm nay bà có khỏe không?"), state: .init(phase: p, updatedAt: now.addingTimeInterval(-60))) } }   // i18n:demo
        card("Check-in: locked (redacted)") { CheckInLockCard(attributes: CheckInDueAttributes(occurrenceId: "oc", question: "Hôm nay bà có khỏe không?"), state: .init(phase: .due(until: nil), updatedAt: now)).modifier(RedactIf(on: true)) }   // i18n:demo
        #else
        Text("ActivityKit is not available here.")
        #endif
    }

    private func card<V: View>(_ label: String, @ViewBuilder _ v: @escaping () -> V) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption2).foregroundStyle(.secondary)
            VStack(spacing: 8) {
                ForEach([ColorScheme.light, .dark], id: \.self) { scheme in
                    v().frame(maxWidth: 360, alignment: .leading)
                        .background(Brand.page).environment(\.colorScheme, scheme)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(.gray.opacity(0.4)))
                }
            }
        }
    }
}

/// Draws the card as the system does on a locked device (`redactionReasons` contains `.privacy`).
private struct RedactIf: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View { if on { content.redacted(reason: .privacy) } else { content } }
}
#else
struct WidgetGalleryView: View { var body: some View { EmptyView() } }
#endif

import Foundation
import os
#if canImport(ActivityKit)
import ActivityKit

/// Starts, updates and ends the two Live Activities. APP-DRIVEN ONLY: the server has no APNs yet, so nothing starts or updates
/// remotely. Every card carries "Updated at HH:mm" and a `staleDate`, so old data reads as old.
///
/// Honest rules (docs/rules.md R2): Help starts only after the SERVER accepted the request and returned its id; the check-in card says
/// "confirmed" only for the state the view model reached after the server accepted. When Live Activities are off (or ActivityKit
/// refuses) every call is a no-op that returns false. Nothing here can throw or crash the app.
@MainActor
final class LiveActivityManager {
    static let shared = LiveActivityManager()
    /// How long a card is trusted without an update (then the system marks it stale).
    static let staleAfter: TimeInterval = 15 * 60
    /// A finished card stays on the lock screen this long, so the person sees the result.
    static let lingerAfterEnd: TimeInterval = 120

    /// Replaced by tests. Default: the user's own switch in Settings.
    var isEnabled: () -> Bool = { ActivityAuthorizationInfo().areActivitiesEnabled }
    private let log = Logger(subsystem: "vn.familyhug.native", category: "liveactivity")

    var helpActivities: [Activity<HelpRequestAttributes>] { Activity<HelpRequestAttributes>.activities }
    var checkInActivities: [Activity<CheckInDueAttributes>] { Activity<CheckInDueAttributes>.activities }

    // MARK: Help

    /// Call right after the server returned the request id. Returns true when a card is on screen.
    @discardableResult
    func startHelp(requestId: String, sentAt: Date, now: Date = Date()) -> Bool {
        guard isEnabled() else { return false }
        if helpActivities.contains(where: { $0.attributes.requestId == requestId }) { return true }   // once per request
        let state = HelpRequestAttributes.ContentState(phase: .sent, updatedAt: now)
        do {
            _ = try Activity.request(attributes: HelpRequestAttributes(requestId: requestId, sentAt: sentAt),
                                     content: content(state, now: now), pushType: nil)
            return true
        } catch { log.error("help start failed: \(String(describing: error), privacy: .public)"); return false }
    }

    func updateHelp(_ phase: HelpRequestAttributes.Phase, now: Date = Date()) async {
        guard isEnabled() else { return }
        let state = HelpRequestAttributes.ContentState(phase: phase, updatedAt: now)
        for a in helpActivities { await a.update(content(state, now: now)) }
    }

    /// The request is closed: show the last state for a moment, then remove the card.
    func endHelp(_ phase: HelpRequestAttributes.Phase, now: Date = Date()) async {
        let state = HelpRequestAttributes.ContentState(phase: phase, updatedAt: now)
        for a in helpActivities { await a.end(content(state, now: now), dismissalPolicy: .after(now.addingTimeInterval(Self.lingerAfterEnd))) }
    }

    // MARK: Check-in due

    /// Follows the check-in view model (called by Home). Starts the card for a pending occurrence, updates it with the state, and
    /// ends it shortly after confirmed / expired or at once when the occurrence is no longer pending.
    func syncCheckIn(occurrenceId: String, question: String, phase: CheckInDueAttributes.Phase?, ending: Bool, now: Date = Date()) async {
        let existing = checkInActivities.filter { $0.attributes.occurrenceId == occurrenceId }
        // Another occurrence's card is out of date the moment Home moves on.
        for a in checkInActivities where a.attributes.occurrenceId != occurrenceId { await a.end(nil, dismissalPolicy: .immediate) }
        guard isEnabled() else { return }
        guard let phase else {                                  // not pending any more: nothing to show
            for a in existing { await a.end(nil, dismissalPolicy: .immediate) }
            return
        }
        let state = CheckInDueAttributes.ContentState(phase: phase, updatedAt: now)
        if existing.isEmpty {
            guard !ending else { return }
            do {
                _ = try Activity.request(attributes: CheckInDueAttributes(occurrenceId: occurrenceId, question: question),
                                         content: content(state, now: now), pushType: nil)
            } catch { log.error("check-in start failed: \(String(describing: error), privacy: .public)") }
            return
        }
        for a in existing {
            if ending { await a.end(content(state, now: now), dismissalPolicy: .after(now.addingTimeInterval(Self.lingerAfterEnd))) }
            else { await a.update(content(state, now: now)) }
        }
    }

    // MARK: Sign-out

    func endAll() async {
        for a in helpActivities { await a.end(nil, dismissalPolicy: .immediate) }
        for a in checkInActivities { await a.end(nil, dismissalPolicy: .immediate) }
    }

    private func content<S: Codable & Hashable>(_ state: S, now: Date) -> ActivityContent<S> {
        ActivityContent(state: state, staleDate: now.addingTimeInterval(Self.staleAfter))
    }
}
#else
@MainActor final class LiveActivityManager {
    static let shared = LiveActivityManager()
    var isEnabled: () -> Bool = { false }
    func endAll() async {}
}
#endif

/// Pure mapping from the app's states to the card's phase (unit tested).
enum LiveActivityMapping {
    #if canImport(ActivityKit)
    /// Server status -> Help card. `who` is nil today (the server does not say who answered).
    static func helpPhase(_ s: SosState, who: String? = nil, now: Date) -> HelpRequestAttributes.Phase {
        switch s {
        case .active: .sent
        case .acknowledged: .acknowledged(by: who, at: now)
        case .resolved: .resolved
        case .cancelled: .cancelled
        }
    }

    /// Check-in view-model state -> card phase. nil = the occurrence is not pending: no card.
    /// `failed` stays "due": the server did NOT accept it, so the person still has to check in.
    static func checkInPhase(_ s: HeroState, dueUntil: Date? = nil) -> (phase: CheckInDueAttributes.Phase, ending: Bool)? {
        switch s {
        case .pending, .failed: (.due(until: dueUntil), false)
        case .submitting: (.sending, false)
        case .queued: (.queued, false)
        case .confirmed(let at): (.confirmed(at: at), true)
        case .expired: (.expired, true)
        case .alreadyConfirmed, .notDue: nil
        }
    }
    #endif
}

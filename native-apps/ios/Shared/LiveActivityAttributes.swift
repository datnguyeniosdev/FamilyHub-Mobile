// Compiled into the app AND the widget extension. The app starts and updates activities; the extension draws them.
// The server has no APNs yet, so activities are app-driven only (no remote start or update).
import Foundation
#if canImport(ActivityKit)
import ActivityKit

/// Help (SOS). Started only after the SERVER accepted the request and returned its id.
/// Copy says the family was notified; it never says emergency services were called.
struct HelpRequestAttributes: ActivityAttributes {
    enum Phase: Codable, Hashable {
        case sent
        /// `by` is nil when the server does not say who (today it does not).
        case acknowledged(by: String?, at: Date)
        case resolved
        case cancelled
        /// The app could not reach the server for a status. The last known state may be old.
        case failedToUpdate
    }
    struct ContentState: Codable, Hashable {
        var phase: Phase
        /// When the app last heard from the server (shown as "Updated at HH:mm").
        var updatedAt: Date
    }
    let requestId: String
    let sentAt: Date
}

/// A check-in that is due. App-driven: the card says when it was last updated and turns stale after `staleDate`.
struct CheckInDueAttributes: ActivityAttributes {
    enum Phase: Codable, Hashable {
        /// `until` is nil when the occurrence carries no deadline (today it does not).
        case due(until: Date?)
        case sending
        case confirmed(at: Date)
        /// Not delivered yet. Never drawn as success.
        case queued
        case expired
    }
    struct ContentState: Codable, Hashable {
        var phase: Phase
        var updatedAt: Date
    }
    let occurrenceId: String
    /// Empty when the question must not appear on the lock screen.
    let question: String
}
#endif

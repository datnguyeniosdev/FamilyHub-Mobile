import Foundation
import Observation

enum HeroState: Equatable {
    case pending, submitting, confirmed(Date), alreadyConfirmed(Date), queued, failed, notDue(String?), expired
}

/// One check-in. A tap sends once (repeat taps while sending are ignored); success is shown only after the server accepted.
@MainActor @Observable
final class CheckInViewModel {
    private(set) var occurrence: Occurrence?
    private(set) var state: HeroState = .pending
    private(set) var loadFailed = false
    /// Nothing is due right now (Home, live).
    private(set) var noneDue = false
    private var repo: CheckInRepository
    private var id: String?
    /// Home shows "the next occurrence" from the server instead of a fixed id.
    var followsNext = false
    private var attached = false

    init(id: String, repo: CheckInRepository) { self.id = id; self.repo = repo }

    /// Switch to the server repository once (views call this lazily with `env.live`).
    func attach(_ live: CheckInRepository?) {
        guard let live, !attached else { return }
        attached = true; repo = live
        if followsNext { id = nil }
    }

    func load() async {
        loadFailed = false; noneDue = false
        _ = await repo.syncOutbox()
        do {
            if id == nil || followsNext, repo.followsServer {
                guard let next = try await repo.nextOccurrenceId() else { occurrence = nil; noneDue = true; return }
                id = next
            }
            guard let id else { return }
            let o = try await repo.fetch(id)
            occurrence = o
            state = switch o.status {
            case .confirmed: .alreadyConfirmed(o.confirmedAt ?? Date())
            case .expired, .cancelled: .expired
            case .notDue: .notDue(o.dueLabel)
            case .pending: .pending
            }
        } catch { loadFailed = true }
    }

    func confirm() async {
        guard let id, state == .pending || state == .failed || state == .queued else { return }   // single flight
        state = .submitting
        do {
            state = .confirmed(try await repo.confirm(id))
        } catch RepositoryError.expired {
            state = .expired
        } catch RepositoryError.notDue {
            state = .notDue(occurrence?.dueLabel)
        } catch RepositoryError.offline {
            state = .queued            // waiting, never drawn as success
        } catch {
            state = .failed
        }
    }
}

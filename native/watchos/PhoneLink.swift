import Foundation
import WatchConnectivity
import WatchKit
import WidgetKit

enum SOSState: Equatable { case idle, sending, sent(Date), failed }
enum SendFailure: Equatable { case notReachable, other }

/// WCSession bridge. The phone owns every rule; this only shows its latest state and asks it to act.
final class PhoneLink: NSObject, ObservableObject, WCSessionDelegate {
    static let group = "group.vn.familyhug.shared"
    static let timeout: TimeInterval = 10

    @Published private(set) var state: WatchState?
    @Published private(set) var transient: CheckState?   // .sending / .failed only
    @Published private(set) var failure: SendFailure?
    @Published private(set) var sos: SOSState = .idle
    @Published private(set) var reachable = false

    private let defaults = UserDefaults(suiteName: PhoneLink.group) ?? .standard
    private var session: WCSession? { WCSession.isSupported() ? WCSession.default : nil }

    var checkState: CheckState? { transient ?? state?.checkIn?.state }

    override init() {
        super.init()
        if let json = defaults.string(forKey: "json") { state = WatchState.decode(json) }
        session?.delegate = self
        session?.activate()
        if let s = session, let json = s.receivedApplicationContext["json"] as? String { apply(json) }
    }

    // MARK: state in

    private func apply(_ json: String) {
        guard let s = WatchState.decode(json) else { return } // v != 1 or garbage: ignore
        if s.signedIn { store(s) } else { wipe() }
        DispatchQueue.main.async {
            self.state = s
            if !s.signedIn { self.transient = nil; self.failure = nil; self.sos = .idle }
            else if self.transient == .failed { self.transient = nil }
        }
    }

    private func store(_ s: WatchState) {
        if let d = try? JSONEncoder().encode(s), let j = String(data: d, encoding: .utf8) {
            defaults.set(j, forKey: "json")
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func wipe() {
        defaults.removeObject(forKey: "json")
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: requests out

    func checkIn() {
        guard transient != .sending, let ci = state?.checkIn, ci.state.tappable else { return }
        transient = .sending; failure = nil
        let body = request("checkin", ["occurrenceId": ci.occurrenceId])
        let rid = body.requestId
        send(body.json, action: "checkin") { [weak self] reply in
            guard let self else { return }
            self.transient = nil
            if let r = reply, r.ok, let st = r.state.flatMap(CheckState.init(rawValue:)), st != .pending, st != .sending {
                self.finish(st, at: r.at)
            } else if reply == nil {
                // No answer: hand to the system queue with the SAME requestId (phone de-duplicates).
                self.queue(body.payload, rid)
            } else {
                self.transient = .failed; self.failure = .other
            }
        }
    }

    private func finish(_ st: CheckState, at: String?) {
        guard var s = state else { return }
        s.checkIn?.state = st
        if st == .confirmed || st == .alreadyConfirmed { s.checkIn?.confirmedAt = at ?? s.checkIn?.confirmedAt }
        state = s; store(s)
        if st == .confirmed { WKInterfaceDevice.current().play(.success) }
    }

    private func queue(_ payload: [String: Any], _ rid: String) {
        guard let s = session, s.activationState == .activated else {
            transient = .failed; failure = .notReachable; return
        }
        s.transferUserInfo(payload) // ponytail: system queue, only for check-in; never for SOS
        failure = nil
        finish(.queued, at: nil)
    }

    func sendSOS() {
        if case .sending = sos { return }
        sos = .sending
        let body = request("sos", [:])
        send(body.json, action: "sos") { [weak self] reply in
            guard let self else { return }
            // SOS is never queued: no reply / not reachable means failed.
            if let r = reply, r.ok, r.state == "sent" {
                self.sos = .sent(Date()); WKInterfaceDevice.current().play(.success)
                DispatchQueue.main.asyncAfter(deadline: .now() + 30) { if case .sent = self.sos { self.sos = .idle } }
            } else { self.sos = .failed }
        }
    }

    func refresh() { send(request("refresh", [:]).json, action: "refresh") { _ in } }

    // MARK: plumbing

    struct Reply { var ok: Bool; var state: String?; var at: String? }

    private func request(_ action: String, _ extra: [String: Any]) -> (json: String, payload: [String: Any], requestId: String) {
        let rid = UUID().uuidString
        var obj: [String: Any] = ["v": 1, "action": action, "requestId": rid]
        extra.forEach { obj[$0] = $1 }
        let data = (try? JSONSerialization.data(withJSONObject: obj)) ?? Data()
        let json = String(data: data, encoding: .utf8) ?? "{}"
        return (json, ["action": action, "json": json], rid)
    }

    /// done(nil) = phone not reachable, error or 10 s timeout. Called once, on main.
    private func send(_ json: String, action: String, done: @escaping (Reply?) -> Void) {
        guard let s = session, s.activationState == .activated, s.isReachable else {
            DispatchQueue.main.async { done(nil) }
            return
        }
        var finished = false
        let finish: (Reply?) -> Void = { r in
            DispatchQueue.main.async { if !finished { finished = true; done(r) } }
        }
        s.sendMessage(["action": action, "json": json], replyHandler: { msg in
            guard let j = msg["json"] as? String,
                  let o = (try? JSONSerialization.jsonObject(with: Data(j.utf8))) as? [String: Any],
                  o["v"] as? Int == 1 else { return finish(Reply(ok: false)) }
            finish(Reply(ok: o["ok"] as? Bool ?? false, state: o["state"] as? String, at: o["at"] as? String))
        }, errorHandler: { _ in finish(nil) })
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.timeout) { finish(nil) }
    }

    // MARK: WCSessionDelegate

    func session(_ s: WCSession, activationDidCompleteWith st: WCSessionActivationState, error: Error?) {
        DispatchQueue.main.async { self.reachable = s.isReachable }
    }
    func sessionReachabilityDidChange(_ s: WCSession) {
        DispatchQueue.main.async { self.reachable = s.isReachable }
    }
    func session(_ s: WCSession, didReceiveApplicationContext ctx: [String: Any]) {
        if let j = ctx["json"] as? String { apply(j) }
    }
}

extension PhoneLink.Reply { init(ok: Bool) { self.init(ok: ok, state: nil, at: nil) } }

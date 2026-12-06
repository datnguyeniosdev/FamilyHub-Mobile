import Flutter
import WatchConnectivity

public class WatchBridgePlugin: NSObject, FlutterPlugin, FlutterStreamHandler, WCSessionDelegate {
  private let lock = NSLock()
  private var sink: FlutterEventSink?
  private var session: WCSession?
  private var handlers: [String: (expiry: Date, reply: ([String: Any]) -> Void)] = [:]
  private var buffered: [[String: String]] = []  // received before Dart listens

  public static func register(with registrar: FlutterPluginRegistrar) {
    let p = WatchBridgePlugin()
    registrar.addMethodCallDelegate(
      p, channel: FlutterMethodChannel(name: "vn.familyhug/watch", binaryMessenger: registrar.messenger()))
    FlutterEventChannel(name: "vn.familyhug/watch/requests", binaryMessenger: registrar.messenger())
      .setStreamHandler(p)
  }

  // Lazy activation. Returns nil on devices without WatchConnectivity (iPad).
  private func ensureSession() -> WCSession? {
    guard WCSession.isSupported() else { return nil }
    if session == nil {
      let s = WCSession.default
      s.delegate = self
      s.activate()
      session = s
    }
    return session
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "status":
      guard let s = ensureSession() else {
        result(["supported": false, "paired": false, "appInstalled": false, "reachable": false])
        return
      }
      result([
        "supported": true,
        "paired": s.isPaired,
        "appInstalled": s.isWatchAppInstalled,
        "reachable": s.isReachable,
      ])
    case "publishState":
      guard let json = (call.arguments as? [String: Any])?["json"] as? String else {
        result(FlutterError(code: "bad_args", message: "json required", details: nil))
        return
      }
      // No watch / not activated yet: state is simply dropped, the next publish wins anyway.
      if let s = ensureSession(), s.activationState == .activated, s.isPaired, s.isWatchAppInstalled {
        do { try s.updateApplicationContext(["json": json]) } catch {
          result(FlutterError(code: "update_failed", message: error.localizedDescription, details: nil))
          return
        }
      }
      result(nil)
    case "reply":
      let a = call.arguments as? [String: Any]
      guard let id = a?["id"] as? String, let json = a?["json"] as? String else {
        result(FlutterError(code: "bad_args", message: "id and json required", details: nil))
        return
      }
      lock.lock()
      let h = handlers.removeValue(forKey: id)
      lock.unlock()
      if let h = h, h.expiry > Date() { h.reply(["json": json]) }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func emit(_ event: [String: String]) {
    DispatchQueue.main.async {
      if let sink = self.sink { sink(event) } else {
        self.lock.lock(); self.buffered.append(event); self.lock.unlock()
      }
    }
  }

  public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    lock.lock(); let pending = buffered; buffered = []; lock.unlock()
    pending.forEach { events($0) }
    _ = ensureSession()
    return nil
  }

  public func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }

  // MARK: WCSessionDelegate

  public func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
  public func sessionDidBecomeInactive(_ session: WCSession) {}
  public func sessionDidDeactivate(_ session: WCSession) { session.activate() }
  public func sessionReachabilityDidChange(_ session: WCSession) {}

  public func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
    guard let json = message["json"] as? String else { replyHandler([:]); return }
    let id = UUID().uuidString
    let now = Date()
    lock.lock()
    handlers = handlers.filter { $0.value.expiry > now }
    handlers[id] = (now.addingTimeInterval(25), replyHandler)
    lock.unlock()
    emit(["id": id, "json": json])
  }

  public func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
    if let json = userInfo["json"] as? String { emit(["id": "", "json": json]) }
  }
}

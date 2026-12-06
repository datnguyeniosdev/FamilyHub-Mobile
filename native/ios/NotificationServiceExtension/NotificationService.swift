// N01 helper. Add as a "Notification Service Extension" target (needs remote push with mutable-content: 1).
// Use: hide sensitive text on the lock screen, attach an occurrence id, and (later) record "delivered" for SOS acknowledgements.
import UserNotifications

final class NotificationService: UNNotificationServiceExtension {
    private var handler: ((UNNotificationContent) -> Void)?
    private var best: UNMutableNotificationContent?

    override func didReceive(_ request: UNNotificationRequest, withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void) {
        handler = contentHandler
        best = request.content.mutableCopy() as? UNMutableNotificationContent
        guard let c = best else { return contentHandler(request.content) }
        c.categoryIdentifier = "checkin"                       // shows the confirm action
        c.threadIdentifier = request.content.userInfo["family"] as? String ?? "family"
        if request.content.userInfo["sos"] != nil { c.interruptionLevel = .timeSensitive }
        contentHandler(c)
    }

    override func serviceExtensionTimeWillExpire() {
        if let h = handler, let c = best { h(c) }
    }
}

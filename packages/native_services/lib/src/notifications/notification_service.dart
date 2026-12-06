/// What the user did with a notification.
enum NotificationActionKind { open, confirm }

/// Both the body tap and the action button carry the same occurrence id (BR-03, idempotent).
class NotificationAction {
  const NotificationAction(this.kind, this.occurrenceId);
  final NotificationActionKind kind;
  final String occurrenceId;
}

class ReminderNotification {
  const ReminderNotification({
    required this.occurrenceId,
    required this.title,
    required this.body,
    required this.confirmLabel,
    this.hideContentOnLockScreen = true,
  });
  final String occurrenceId;
  final String title;
  final String body;
  final String confirmLabel;

  /// Spec N01/N02: sensitive details can be hidden on the lock screen.
  final bool hideContentOnLockScreen;
}

/// Port. Adapters: [LocalNotificationService] today, FCM/APNs gateway for remote push later.
abstract interface class NotificationService {
  Future<void> init();

  /// Returns false when the user denied; the UI then guides to OS settings and must not claim "sent".
  Future<bool> requestPermission();
  Stream<NotificationAction> get actions;
  Future<void> showReminder(ReminderNotification n);
  Future<void> cancel(String occurrenceId);
}

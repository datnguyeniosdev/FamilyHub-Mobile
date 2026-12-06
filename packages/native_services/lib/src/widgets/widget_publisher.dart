/// Data the home-screen widgets render (W01-W05). Widgets show possibly stale data, so [updatedAt] is mandatory.
class WidgetSnapshot {
  const WidgetSnapshot({
    required this.updatedAt,
    this.occurrenceId,
    this.checkInState,
    this.dueLabel,
    this.question,
    this.actionLabel,
    this.confirmedAt,
    this.familyName,
    this.confirmedCount = 0,
    this.pendingCount = 0,
    this.overdueCount = 0,
    this.nextTime,
    this.nextQuestion,
    this.callName,
    this.callPhone,
    this.hideSensitive = true,
  });
  final DateTime updatedAt;
  final String? occurrenceId;

  /// pending | confirmed | alreadyConfirmed | queued | failed | notDue | expired; null = no request.
  /// Only the app writes it, and only after the server accepted a confirmation (BR-04).
  final String? checkInState;

  /// When a not-due request opens, e.g. "13:00".
  final String? dueLabel;
  final String? question;
  final String? actionLabel;
  final DateTime? confirmedAt;
  final String? familyName;
  final int confirmedCount;
  final int pendingCount;
  final int overdueCount;

  /// W03 Next schedule ("HH:mm" and its question).
  final String? nextTime;
  final String? nextQuestion;

  /// W05 Family call: the primary emergency contact.
  final String? callName;
  final String? callPhone;

  /// When true the native widget must not show questions or names on a locked screen (spec W: protect sensitive content).
  final bool hideSensitive;
}

/// Port. Adapter writes to the shared container (iOS App Group / Android SharedPreferences) and asks the native widget to reload.
abstract interface class WidgetPublisher {
  Future<void> init();
  Future<void> publish(WidgetSnapshot snapshot);

  /// A tap on the widget cannot reach the server by itself: the widget leaves the occurrence id here
  /// (state shown as "waiting"), and the app sends it with the normal use case on its next run.
  /// Returns the id once and clears it. Idempotent downstream (same occurrence id).
  Future<String?> takePendingConfirm();

  /// Fires when a widget opens the app (fallback to F01 when direct action is unsupported).
  Stream<Uri> get launches;
}

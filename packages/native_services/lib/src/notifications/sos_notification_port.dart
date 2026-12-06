/// The user tapped an SOS notification (the body; there is no action button on purpose: acknowledging happens in the app,
/// after the person has seen who needs help).
class SosNotificationTap {
  const SosNotificationTap({required this.requestId, required this.helper});
  final String requestId;

  /// true for the nearby-helper alert (different screen: the helper is not part of the family).
  final bool helper;
}

/// Shows SOS alerts and their silent retraction. Both use the SAME notification id, so a later message replaces the earlier
/// one instead of stacking. Text must not contain names or addresses (lock screens): the app shows details after the tap.
abstract interface class SosNotificationPort {
  Stream<SosNotificationTap> get sosTaps;

  /// Audible, high priority.
  Future<void> showSosAlert({
    required int id,
    required String requestId,
    required bool helper,
    required String title,
    required String body,
  });

  /// Replaces the alert with a passive update: no sound, no heads-up.
  Future<void> showSosCancelled({required int id, required String title, required String body});
}

/// Where remote data messages come from (FCM). Port only, like [PushTokenSource].
abstract interface class PushMessageSource {
  Stream<Map<String, String>> get messages;
}

class NoPushMessageSource implements PushMessageSource {
  const NoPushMessageSource();
  @override
  Stream<Map<String, String>> get messages => const Stream.empty();
}

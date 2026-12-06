/// Where the device's remote-push token comes from (FCM on both platforms; APNs goes through FCM).
/// Port only: the adapter needs `firebase_messaging` plus the project's Firebase files (google-services.json,
/// GoogleService-Info.plist, APNs key), which are not part of this repo yet. Until then [NoPushTokenSource] is used and the
/// app simply has no remote push (local reminders keep working).
abstract interface class PushTokenSource {
  /// Current token, or null when push is unavailable or not permitted.
  Future<String?> current();

  /// Emits whenever the provider rotates the token.
  Stream<String> get changes;
}

class NoPushTokenSource implements PushTokenSource {
  const NoPushTokenSource();
  @override
  Future<String?> current() async => null;
  @override
  Stream<String> get changes => const Stream.empty();
}

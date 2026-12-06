import 'package:firebase_messaging/firebase_messaging.dart';

/// The few FirebaseMessaging calls the adapter needs. A seam so the logic is testable without the plugin.
abstract interface class FcmGateway {
  /// Asks the OS for permission to show notifications (iOS; Android 13+). Returns whether it was granted.
  Future<bool> requestPermission();

  /// The FCM registration token, or null when unavailable (no permission, simulator without APNs, offline).
  Future<String?> token();
  Stream<String> get tokenRefresh;

  /// Data of messages that arrive while the app is in the foreground.
  Stream<Map<String, dynamic>> get foregroundData;
}

class FirebaseGateway implements FcmGateway {
  FirebaseGateway([FirebaseMessaging? m]) : _m = m ?? FirebaseMessaging.instance;
  final FirebaseMessaging _m;

  @override
  Future<bool> requestPermission() async {
    final s = await _m.requestPermission(alert: true, badge: true, sound: true);
    return s.authorizationStatus == AuthorizationStatus.authorized || s.authorizationStatus == AuthorizationStatus.provisional;
  }

  @override
  Future<String?> token() async {
    try {
      return await _m.getToken();
    } on Object {
      return null; // e.g. APNs token not ready yet: the registrar tries again on resume / token refresh
    }
  }

  @override
  Stream<String> get tokenRefresh => _m.onTokenRefresh;

  @override
  Stream<Map<String, dynamic>> get foregroundData => FirebaseMessaging.onMessage.map((m) => m.data);
}

import 'package:native_services/native_services.dart';

import 'fcm_gateway.dart';

/// FCM as the app's push token source and remote message source (both ports in native_services).
/// Messages are reduced to `Map<String, String>`: the server sends ids and a category only.
class FcmPushSource implements PushTokenSource, PushMessageSource {
  FcmPushSource(this._g);
  final FcmGateway _g;

  @override
  Future<String?> current() => _g.token();

  @override
  Stream<String> get changes => _g.tokenRefresh;

  @override
  Stream<Map<String, String>> get messages => _g.foregroundData.map(
    (d) => {for (final e in d.entries) e.key: '${e.value}'},
  );

  /// Call from a user action (e.g. "Bật thông báo"), not at startup: the OS prompt needs context.
  Future<bool> requestPermission() => _g.requestPermission();
}

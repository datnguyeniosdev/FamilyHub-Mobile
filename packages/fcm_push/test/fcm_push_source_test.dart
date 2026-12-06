import 'dart:async';

import 'package:fcm_push/fcm_push_source.dart';
import 'package:fcm_push/fcm_gateway.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:native_services/native_services.dart';

class _Gateway implements FcmGateway {
  _Gateway(this.tokenValue);
  String? tokenValue;
  bool granted = true;
  final refresh = StreamController<String>.broadcast();
  final fg = StreamController<Map<String, dynamic>>.broadcast();
  @override
  Future<bool> requestPermission() async => granted;
  @override
  Future<String?> token() async => tokenValue;
  @override
  Stream<String> get tokenRefresh => refresh.stream;
  @override
  Stream<Map<String, dynamic>> get foregroundData => fg.stream;
}

void main() {
  test('exposes the token, token rotation and string-only messages through the app ports', () async {
    final g = _Gateway('tok-1');
    final src = FcmPushSource(g);
    final PushTokenSource tokens = src;
    final PushMessageSource msgs = src;
    expect(await tokens.current(), 'tok-1');
    g.tokenValue = null; // e.g. APNs token not ready: the app simply has no token yet
    expect(await tokens.current(), isNull);

    final rotated = <String>[];
    final got = <Map<String, String>>[];
    final s1 = tokens.changes.listen(rotated.add);
    final s2 = msgs.messages.listen(got.add);
    g.refresh.add('tok-2');
    g.fg.add({'category': 'emergency_request', 'seq': 42, 'thread': 'sos:r1'}); // FCM may hand over non-string values
    await Future<void>.delayed(Duration.zero);
    expect(rotated, ['tok-2']);
    expect(got.single, {'category': 'emergency_request', 'seq': '42', 'thread': 'sos:r1'});
    await s1.cancel();
    await s2.cancel();
  });

  test('permission is requested only on demand and reports the answer', () async {
    final g = _Gateway('t')..granted = false;
    final src = FcmPushSource(g);
    expect(await src.requestPermission(), isFalse);
    g.granted = true;
    expect(await src.requestPermission(), isTrue);
  });
}

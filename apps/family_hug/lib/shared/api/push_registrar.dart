import 'dart:async';
import 'dart:io' show Platform;

import 'package:native_services/native_services.dart';

import 'api_client.dart';

/// Keeps the server's copy of this device's push token current (POST /devices/push-token, adult or paired member).
/// A token is registered at most once per value; failures are retried the next time [sync] runs (sign-in, app resume).
class PushRegistrar {
  PushRegistrar(this._api, this._source, {String Function()? platform})
    : _platform = platform ?? (() => Platform.isIOS ? 'ios' : 'android');
  final ApiClient _api;
  final PushTokenSource _source;
  final String Function() _platform;
  String? _registered;
  StreamSubscription<String>? _sub;

  /// Registers the current token if it changed. Needs a signed-in session; silently does nothing otherwise.
  Future<bool> sync() async {
    if (_api.tokens.access == null) return false;
    final token = await _source.current();
    if (token == null || token == _registered) return token != null;
    return _send(token);
  }

  /// Also react to token rotation while the app runs.
  void listen() {
    _sub ??= _source.changes.listen((t) {
      if (_api.tokens.access != null && t != _registered) unawaited(_send(t));
    });
  }

  Future<bool> _send(String token) async {
    final r = await guard(
      () => _api.post(
        '/devices/push-token',
        body: {'token': token, 'platform': _platform()},
      ),
    );
    if (r.isOk) _registered = token;
    return r.isOk;
  }

  /// Forget local state (sign-out): the next sign-in registers again, binding the token to the new owner.
  void reset() => _registered = null;

  Future<void> dispose() async => _sub?.cancel();
}

import 'dart:async';

import 'package:flutter/services.dart';

class WatchStatus {
  const WatchStatus({
    required this.supported,
    required this.paired,
    required this.appInstalled,
    required this.reachable,
  });
  final bool supported;
  final bool paired;
  final bool appInstalled;
  final bool reachable;
}

/// One message from the watch. [json] is opaque to the transport.
class WatchRequest {
  const WatchRequest({required this.id, required this.json});

  /// Empty when the message expects no reply (iOS transferUserInfo).
  final String id;
  final String json;
}

abstract interface class WatchTransport {
  Future<WatchStatus> status();

  /// Latest-wins state for the watch (iOS updateApplicationContext key `json`;
  /// Android DataClient item path /state, key `json`).
  Future<void> publishState(String json);

  /// Requests from the watch.
  Stream<WatchRequest> get requests;

  /// Answer a request by id. No-op for requests with an empty or expired id.
  Future<void> reply(String id, String json);
}

class MethodChannelWatchTransport implements WatchTransport {
  MethodChannelWatchTransport({MethodChannel? methods, EventChannel? events})
    : _methods = methods ?? const MethodChannel('vn.familyhug/watch'),
      _events = events ?? const EventChannel('vn.familyhug/watch/requests');

  final MethodChannel _methods;
  final EventChannel _events;

  @override
  Future<WatchStatus> status() async {
    final m = await _methods.invokeMapMethod<String, Object?>('status') ?? {};
    bool b(String k) => m[k] == true;
    return WatchStatus(
      supported: b('supported'),
      paired: b('paired'),
      appInstalled: b('appInstalled'),
      reachable: b('reachable'),
    );
  }

  @override
  Future<void> publishState(String json) =>
      _methods.invokeMethod<void>('publishState', {'json': json});

  @override
  Stream<WatchRequest> get requests =>
      _events.receiveBroadcastStream().map((e) {
        final m = e as Map;
        return WatchRequest(id: m['id'] as String, json: m['json'] as String);
      });

  @override
  Future<void> reply(String id, String json) {
    if (id.isEmpty) return Future.value();
    return _methods.invokeMethod<void>('reply', {'id': id, 'json': json});
  }
}

import 'dart:async';

import 'watch_bridge.dart';

class FakeWatchTransport implements WatchTransport {
  FakeWatchTransport({
    this.currentStatus = const WatchStatus(
      supported: true,
      paired: true,
      appInstalled: true,
      reachable: true,
    ),
  });

  WatchStatus currentStatus;
  final List<String> published = [];
  final Map<String, String> replies = {};
  final _requests = StreamController<WatchRequest>.broadcast();

  @override
  Future<WatchStatus> status() async => currentStatus;

  @override
  Future<void> publishState(String json) async => published.add(json);

  @override
  Stream<WatchRequest> get requests => _requests.stream;

  @override
  Future<void> reply(String id, String json) async {
    if (id.isNotEmpty) replies[id] = json;
  }

  /// Test helper: simulate a message from the watch.
  void pushRequest(String id, String json) =>
      _requests.add(WatchRequest(id: id, json: json));
}

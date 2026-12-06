import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_bridge/watch_bridge.dart';
import 'package:watch_bridge/watch_bridge_testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const methods = MethodChannel('vn.familyhug/watch');
  const events = EventChannel('vn.familyhug/watch/requests');

  test('fake records state and replies', () async {
    final f = FakeWatchTransport();
    final got = <WatchRequest>[];
    f.requests.listen(got.add);
    f.pushRequest('a', '{"x":1}');
    await f.publishState('s1');
    await f.reply('a', 'r');
    await f.reply('', 'ignored');
    await Future<void>.delayed(Duration.zero);
    expect(got.single.json, '{"x":1}');
    expect(f.published, ['s1']);
    expect(f.replies, {'a': 'r'});
  });

  test('method channel transport', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(methods, (c) async {
      calls.add(c);
      if (c.method == 'status') {
        return {
          'supported': true,
          'paired': true,
          'appInstalled': false,
          'reachable': false,
        };
      }
      return null;
    });
    messenger.setMockStreamHandler(
      events,
      MockStreamHandler.inline(
        onListen: (_, sink) {
          sink.success({'id': 'i1', 'json': '{"a":1}'});
          sink.success({'id': '', 'json': '{"b":2}'});
        },
      ),
    );
    addTearDown(() {
      messenger.setMockMethodCallHandler(methods, null);
      messenger.setMockStreamHandler(events, null);
    });

    final t = MethodChannelWatchTransport();
    final s = await t.status();
    expect(
      [s.supported, s.paired, s.appInstalled, s.reachable],
      [true, true, false, false],
    );
    await t.publishState('st');
    await t.reply('i1', 'rep');
    await t.reply('', 'skipped');
    expect(calls.map((c) => c.method), ['status', 'publishState', 'reply']);
    expect(calls[1].arguments, {'json': 'st'});
    expect(calls[2].arguments, {'id': 'i1', 'json': 'rep'});

    final reqs = await t.requests.take(2).toList();
    expect(reqs.map((r) => r.id), ['i1', '']);
    expect(reqs[0].json, '{"a":1}');
  });
}

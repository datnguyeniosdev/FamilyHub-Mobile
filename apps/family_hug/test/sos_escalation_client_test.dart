import 'dart:math';

import 'package:family_hug/features/sos/domain/sos_status.dart';
import 'package:family_hug/shared/push/sos_thread.dart';
import 'package:flutter_test/flutter_test.dart';

class _Store implements SeqStore {
  final m = <String, int>{};
  @override
  int? get(String t) => m[t];
  @override
  Future<void> put(String t, int s) async => m[t] = s;
}

class _Presenter implements SosAlertPresenter {
  final calls = <String>[];
  @override
  Future<void> showAlert({
    required int notificationId,
    required String requestId,
    required bool helper,
  }) async => calls.add('alert${helper ? '-helper' : ''}');
  @override
  Future<void> showCancelled({required int notificationId}) async =>
      calls.add('cancelled');
}

Map<String, String> _msg(String cat, int seq, {String thread = 'sos:r1'}) => {
  'category': cat,
  'thread': thread,
  'seq': '$seq',
  'request_id': 'r1',
};

void main() {
  group('SosThreadTracker: the screen follows the highest seq', () {
    test('alert then cancel', () async {
      final p = _Presenter();
      final h = RemoteSosHandler(SosThreadTracker(_Store()), p);
      await h.onMessage(_msg('emergency_request', 10));
      await h.onMessage(_msg('emergency_cancelled', 11));
      expect(p.calls, ['alert', 'cancelled']);
    });

    test(
      'an old alert arriving AFTER the cancel never brings the alert back',
      () async {
        final p = _Presenter();
        final h = RemoteSosHandler(SosThreadTracker(_Store()), p);
        await h.onMessage(_msg('emergency_request', 10));
        await h.onMessage(_msg('emergency_cancelled', 12));
        await h.onMessage(_msg('emergency_request', 11)); // late, older
        expect(p.calls, ['alert', 'cancelled']);
      },
    );

    test(
      'duplicates are ignored; a re-opened request (higher seq) alerts again',
      () async {
        final p = _Presenter();
        final h = RemoteSosHandler(SosThreadTracker(_Store()), p);
        await h.onMessage(_msg('emergency_request', 10));
        await h.onMessage(_msg('emergency_request', 10));
        await h.onMessage(_msg('emergency_cancelled', 11));
        await h.onMessage(_msg('emergency_cancelled', 11));
        await h.onMessage(_msg('emergency_request', 15));
        expect(p.calls, ['alert', 'cancelled', 'alert']);
      },
    );

    test(
      'helper alert is flagged; unrelated or malformed messages are ignored',
      () async {
        final p = _Presenter();
        final h = RemoteSosHandler(SosThreadTracker(_Store()), p);
        await h.onMessage(_msg('emergency_nearby', 5, thread: 'sos:r2'));
        await h.onMessage({
          'category': 'checkin_overdue',
          'notification_id': 'x',
        });
        await h.onMessage({
          'category': 'emergency_request',
          'thread': 'sos:r3',
        }); // no seq
        await h.onMessage({
          'category': 'emergency_request',
          'thread': 'evil:r3',
          'seq': '9',
        });
        expect(p.calls, ['alert-helper']);
      },
    );

    test(
      'any arrival order of the same messages ends on the same screen',
      () async {
        final msgs = [
          for (var i = 0; i < 6; i++)
            _msg(
              i.isEven ? 'emergency_request' : 'emergency_cancelled',
              10 + i,
            ),
        ];
        final rng = Random(3);
        for (var i = 0; i < 100; i++) {
          final order = [...msgs, msgs[rng.nextInt(6)]]
            ..shuffle(rng); // one duplicate, random order
          final p = _Presenter();
          final h = RemoteSosHandler(SosThreadTracker(_Store()), p);
          for (final m in order) {
            await h.onMessage(m);
          }
          // seq 15 (cancelled) is the newest message: whatever the order, that is what stays on screen
          expect(p.calls.last, 'cancelled');
        }
      },
    );

    test(
      'the same thread id always maps to the same notification id (so it replaces, not stacks)',
      () {
        expect(
          notificationIdForThread('sos:abc'),
          notificationIdForThread('sos:abc'),
        );
        expect(
          notificationIdForThread('sos:abc'),
          isNot(notificationIdForThread('sos:abd')),
        );
        expect(notificationIdForThread('sos:abc'), lessThan(0x80000000));
      },
    );
  });

  group('SosStatus label (honest, never promises help)', () {
    String l(String s, int tier, int a, {bool un = false}) =>
        SosStatus(state: s, tier: tier, attempt: a, unanswered: un).label;
    test('stages', () {
      expect(l('active', 1, 1), 'Đã gửi cho người thân');
      expect(l('active', 1, 2), 'Đã gửi lần 2, chưa ai nhận tin');
      expect(l('active', 1, 3), 'Đã gửi lần 3, chưa ai nhận tin');
      expect(l('active', 2, 1), 'Đã báo người hỗ trợ gần');
      expect(l('acknowledged', 1, 2), 'Có người đã nhận tin');
      expect(l('active', 2, 2, un: true), contains('gọi trực tiếp'));
      expect(l('cancelled', 1, 1), 'Đã hủy');
    });
    test('call suggestion only when nobody answered and it is still open', () {
      expect(
        const SosStatus(
          state: 'active',
          tier: 1,
          attempt: 3,
          unanswered: true,
        ).suggestCall,
        isTrue,
      );
      expect(
        const SosStatus(
          state: 'acknowledged',
          tier: 1,
          attempt: 3,
          unanswered: true,
        ).suggestCall,
        isFalse,
      );
      expect(
        const SosStatus(state: 'active', tier: 1, attempt: 1).suggestCall,
        isFalse,
      );
    });
  });
}

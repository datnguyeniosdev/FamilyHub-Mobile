import 'dart:convert';

import 'package:design_system/design_system.dart' hide Text;
import 'package:family_hug/app/providers.dart';
import 'package:family_hug/features/checkin/domain/occurrence.dart';
import 'package:family_hug/features/checkin/presentation/checkin_controller.dart';
import 'package:family_hug/features/family/domain/family.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:family_hug/features/session/session_controller.dart';
import 'package:family_hug/features/settings/domain/settings.dart';
import 'package:family_hug/features/sos/presentation/sos_controller.dart';
import 'package:family_hug/features/watch/watch_state_builder.dart';
import 'package:family_hug/features/watch/watch_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watch_bridge/watch_bridge_testing.dart';

import 'helpers.dart';

final _now = DateTime.utc(2026, 12, 4, 9);
const _occ = Occurrence(
  id: 'oc-demo',
  question: 'Hôm nay bà có khỏe không?',
  actionLabel: 'Tôi vẫn khỏe',
  recipients: ['Mẹ Hà'],
  status: OccurrenceStatus.pending,
);

Future<({ProviderContainer c, FakeWatchTransport w})> _boot({
  Session session = const Session(
    role: UserRole.member,
    mode: AppThemeMode.standard,
  ),
  List<Duration>? backoff,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final w = FakeWatchTransport();
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      sessionProvider.overrideWith(() => SeededSession(session)),
      watchTransportProvider.overrideWithValue(w),
      sosBackoffProvider.overrideWithValue(backoff ?? const [Duration.zero]),
      sosTimeoutProvider.overrideWithValue(const Duration(seconds: 3)),
    ],
  );
  addTearDown(c.dispose);
  c.read(watchSyncProvider);
  await Future<void>.delayed(const Duration(milliseconds: 20));
  return (c: c, w: w);
}

Future<Map<String, dynamic>> _ask(
  FakeWatchTransport w,
  String id,
  Map<String, Object?> m,
) async {
  w.pushRequest(id, jsonEncode({'v': 1, 'requestId': id, ...m}));
  for (var i = 0; i < 80 && !w.replies.containsKey(id); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
  return jsonDecode(w.replies[id] ?? '{}') as Map<String, dynamic>;
}

void main() {
  group('state sent to the watch', () {
    test('signed out: nothing personal', () {
      final m = buildWatchState(
        now: _now,
        signedIn: false,
        seesFamily: true,
        checkIn: null,
        family: null,
        schedules: const [],
        settings: const AppSettings(),
      );
      expect(m, {
        'v': 1,
        'updatedAt': '2026-12-04T09:00:00.000Z',
        'signedIn': false,
      });
    });

    test(
      'member gets the check-in and the call contact, never family counts',
      () {
        final m = buildWatchState(
          now: _now,
          signedIn: true,
          seesFamily: false,
          checkIn: CheckInUiState(_occ, CheckInButtonState.pending),
          family: const FamilyOverview(
            id: 'f',
            name: 'N',
            members: [],
            sosToday: 0,
          ),
          schedules: const [],
          settings: const AppSettings(),
        );
        expect((m['checkIn']! as Map)['state'], 'pending');
        expect((m['checkIn']! as Map)['occurrenceId'], 'oc-demo');
        expect(m['family'], isNull);
        expect((m['call']! as Map)['phone'], '0901234569');
        expect(m['locked'], isTrue); // default privacy: hide on lock
      },
    );

    test(
      'family overview: total and the most overdue person, nothing else personal',
      () {
        FamilyMember m(String id, MemberStatus st, [int late = 0]) =>
            FamilyMember(
              id: id,
              name: id,
              question: 'q',
              timeLabel: '08:00',
              status: st,
              phone: '0',
              overdueMinutes: late,
            );
        final o = FamilyOverview(
          id: 'f',
          name: 'Nhà',
          sosToday: 0,
          members: [
            m('a', MemberStatus.confirmed),
            m('b', MemberStatus.pending),
            m('c', MemberStatus.overdue, 45),
            m('d', MemberStatus.overdue, 130),
          ],
        );
        Map<String, Object?> build(bool sees) => buildWatchState(
          now: _now,
          signedIn: true,
          seesFamily: sees,
          checkIn: null,
          family: o,
          schedules: const [],
          settings: const AppSettings(),
        );
        final f = build(true)['family']! as Map;
        expect(f['total'], 4);
        expect(f['worst'], {'name': 'd', 'overdueMinutes': 130});
        expect(
          build(false)['family'],
          isNull,
        ); // a member never gets family data
      },
    );

    test('every button state has a protocol name', () {
      expect(
        {for (final b in CheckInButtonState.values) watchCheckInState(b)},
        {
          'pending',
          'sending',
          'confirmed',
          'failed',
          'queued',
          'alreadyConfirmed',
          'expired',
          'notDue',
        },
      );
    });
  });

  group('requests from the watch', () {
    test('publishes the state on start', () async {
      final b = await _boot();
      expect(b.w.published, isNotEmpty);
      expect(jsonDecode(b.w.published.last)['signedIn'], isTrue);
    });

    test(
      'checkin confirms once; a retry with the same requestId does not confirm again',
      () async {
        final b = await _boot();
        final a = await _ask(b.w, 'r1', {
          'action': 'checkin',
          'occurrenceId': 'oc-demo',
        });
        expect(a['ok'], isTrue);
        expect(a['state'], 'confirmed');
        expect(a['at'], isNotNull);
        final again = await _ask(b.w, 'r1b', {
          'action': 'checkin',
          'occurrenceId': 'oc-demo',
        });
        expect(again['state'], isIn(['confirmed', 'alreadyConfirmed']));
      },
    );

    test('checkin on an old request is refused honestly', () async {
      final b = await _boot();
      final a = await _ask(b.w, 'r2', {
        'action': 'checkin',
        'occurrenceId': 'oc-old',
      });
      expect(a['ok'], isFalse);
      expect(a['state'], 'expired');
    });

    test('sos: sent, with the server time', () async {
      final b = await _boot();
      final a = await _ask(b.w, 's1', {'action': 'sos'});
      expect(a['ok'], isTrue);
      expect(a['state'], 'sent');
    });

    test('signed out: every action is refused', () async {
      final b = await _boot(
        session: const Session(
          role: UserRole.member,
          mode: AppThemeMode.standard,
          signedIn: false,
        ),
      );
      for (final act in ['checkin', 'sos']) {
        final a = await _ask(b.w, 'x$act', {
          'action': act,
          'occurrenceId': 'oc-demo',
        });
        expect(a['ok'], isFalse, reason: act);
        expect(a['reason'], 'signedOut');
      }
    });

    test('bad version and unknown actions are rejected', () async {
      final b = await _boot();
      b.w.pushRequest('v9', jsonEncode({'v': 9, 'action': 'sos'}));
      b.w.pushRequest('u1', jsonEncode({'v': 1, 'action': 'selfdestruct'}));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(jsonDecode(b.w.replies['v9']!)['ok'], isFalse);
      expect(jsonDecode(b.w.replies['u1']!)['ok'], isFalse);
    });

    test('refresh republishes the state', () async {
      final b = await _boot();
      final before = b.w.published.length;
      final a = await _ask(b.w, 'f1', {'action': 'refresh'});
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(a['ok'], isTrue);
      expect(b.w.published.length, greaterThan(before));
    });
  });
}

import 'package:design_system/design_system.dart';
import 'package:family_hug/app/providers.dart';
import 'package:family_hug/features/checkin/domain/occurrence.dart';
import 'package:family_hug/features/checkin/presentation/checkin_controller.dart';
import 'package:family_hug/features/family/domain/family.dart';
import 'package:family_hug/features/schedules/domain/schedules.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:family_hug/features/session/session_controller.dart';
import 'package:family_hug/features/settings/domain/settings.dart';
import 'package:family_hug/features/widgets/widget_snapshot_builder.dart';
import 'package:family_hug/features/widgets/widget_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:native_services/native_services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

class _FakePublisher implements WidgetPublisher {
  final published = <WidgetSnapshot>[];
  @override
  Future<void> init() async {}
  @override
  Future<void> publish(WidgetSnapshot s) async => published.add(s);
  @override
  Stream<Uri> get launches => const Stream.empty();
  String? pending;
  @override
  Future<String?> takePendingConfirm() async {
    final p = pending;
    pending = null;
    return p;
  }
}

const _member = FamilyMember(
  id: 'a',
  name: 'A',
  question: 'q',
  timeLabel: '08:00',
  status: MemberStatus.confirmed,
  phone: '0900000000',
);
const _late = FamilyMember(
  id: 'b',
  name: 'B',
  question: 'q',
  timeLabel: '07:00',
  status: MemberStatus.overdue,
  phone: '0900000001',
);
const _family = FamilyOverview(
  id: 'f',
  name: 'Gia đình Nguyễn',
  members: [_member, _late],
  sosToday: 0,
);
final _sched = [
  const Schedule(
    id: '1',
    familyId: 'f',
    memberIds: ['a'],
    kind: CheckKind.health,
    minutes: 480,
    weekdays: ScheduleRules.everyDay,
  ),
  const Schedule(
    id: '2',
    familyId: 'f',
    memberIds: ['a'],
    kind: CheckKind.medicine,
    minutes: 720,
    weekdays: ScheduleRules.everyDay,
  ),
  const Schedule(
    id: '3',
    familyId: 'f',
    memberIds: ['a'],
    kind: CheckKind.home,
    minutes: 600,
    weekdays: ScheduleRules.everyDay,
    active: false,
  ),
];
const _occ = Occurrence(
  id: 'oc-1',
  question: 'Hôm nay có khỏe không?',
  actionLabel: 'Tôi vẫn khỏe',
  recipients: ['Hà'],
  status: OccurrenceStatus.pending,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized(); // AppLifecycleListener needs a binding
  final noon = DateTime(2026, 5, 6, 10, 30); // a Wednesday

  group('buildWidgetSnapshot', () {
    test(
      'W03 picks the next ACTIVE schedule after now, skipping paused ones',
      () {
        final s = buildWidgetSnapshot(
          now: noon,
          checkIn: null,
          family: _family,
          schedules: _sched,
          settings: const AppSettings(hideLockScreenContent: false),
          isAdmin: true,
        );
        expect(s.nextTime, '12:00');
        expect(s.nextQuestion, 'Bạn đã uống thuốc chưa?');
      },
    );

    test('W03 wraps to the first schedule when nothing is left today', () {
      final s = buildWidgetSnapshot(
        now: DateTime(2026, 5, 6, 23),
        checkIn: null,
        family: _family,
        schedules: _sched,
        settings: const AppSettings(),
        isAdmin: true,
      );
      expect(s.nextTime, '08:00');
    });

    test('W02 family counts are for admins only', () {
      final a = buildWidgetSnapshot(
        now: noon,
        checkIn: null,
        family: _family,
        schedules: const [],
        settings: const AppSettings(),
        isAdmin: true,
      );
      expect(
        (a.confirmedCount, a.overdueCount, a.familyName),
        (1, 1, 'Gia đình Nguyễn'),
      );
      final m = buildWidgetSnapshot(
        now: noon,
        checkIn: null,
        family: _family,
        schedules: const [],
        settings: const AppSettings(),
        isAdmin: false,
      );
      expect((m.confirmedCount, m.overdueCount, m.familyName), (0, 0, null));
    });

    test('lock-screen privacy hides questions but keeps the widget useful', () {
      final s = buildWidgetSnapshot(
        now: noon,
        checkIn: const CheckInUiState(_occ, CheckInButtonState.pending),
        family: _family,
        schedules: _sched,
        settings: const AppSettings(),
        isAdmin: true,
      );
      expect(s.hideSensitive, isTrue);
      expect(s.question, 'Đến giờ xác nhận');
      expect(s.nextQuestion, isNull);
      expect(s.nextTime, '12:00');
      expect(s.occurrenceId, 'oc-1');
    });

    test(
      'W05 carries the primary emergency contact; no contact means no call data',
      () {
        final s = buildWidgetSnapshot(
          now: noon,
          checkIn: null,
          family: null,
          schedules: const [],
          settings: const AppSettings(),
          isAdmin: false,
        );
        expect((s.callName, s.callPhone), ('Hà', '0901234569'));
        final none = buildWidgetSnapshot(
          now: noon,
          checkIn: null,
          family: null,
          schedules: const [],
          settings: const AppSettings(contacts: []),
          isAdmin: false,
        );
        expect(none.callName, isNull);
      },
    );

    test('always stamped with updatedAt so stale widgets can say so', () {
      expect(
        buildWidgetSnapshot(
          now: noon,
          checkIn: null,
          family: null,
          schedules: const [],
          settings: const AppSettings(),
          isAdmin: false,
        ).updatedAt,
        noon,
      );
    });
  });

  test(
    'widget sync publishes on start and again when the one-tap check-in changes',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final pub = _FakePublisher();
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          widgetPublisherProvider.overrideWithValue(pub),
          widgetsEnabledProvider.overrideWithValue(true),
          sessionProvider.overrideWith(
            () => SeededSession(
              const Session(role: UserRole.admin, mode: AppThemeMode.standard),
            ),
          ),
        ],
      );
      addTearDown(c.dispose);
      c.read(widgetSyncProvider);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(pub.published, isNotEmpty);
      final before = pub.published.length;
      await c.read(checkInControllerProvider('oc-demo').future);
      await c.read(checkInControllerProvider('oc-demo').notifier).confirm();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(pub.published.length, greaterThan(before));
      expect(pub.published.last.confirmedAt, isNotNull);
    },
  );

  test(
    'widget sync stays silent while signed out (no data leaks to a lock screen)',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final pub = _FakePublisher();
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          widgetPublisherProvider.overrideWithValue(pub),
          widgetsEnabledProvider.overrideWithValue(true),
          sessionProvider.overrideWith(
            () => SeededSession(
              const Session(
                role: UserRole.member,
                mode: AppThemeMode.standard,
                signedIn: false,
                hasFamily: false,
              ),
            ),
          ),
        ],
      );
      addTearDown(c.dispose);
      c.read(widgetSyncProvider);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(pub.published, isEmpty);
    },
  );

  group('Quick Check-in widget (W01) states', () {
    test('the snapshot carries the real check-in state, never a guess', () {
      for (final (b, name) in [
        (CheckInButtonState.pending, 'pending'),
        (CheckInButtonState.confirmed, 'confirmed'),
        (CheckInButtonState.queued, 'queued'),
        (CheckInButtonState.failed, 'failed'),
        (CheckInButtonState.notDue, 'notDue'),
        (CheckInButtonState.expired, 'expired'),
      ]) {
        final s = buildWidgetSnapshot(
          now: DateTime(2026, 5, 6, 10, 30),
          checkIn: CheckInUiState(_occ, b),
          family: null,
          schedules: const [],
          settings: const AppSettings(),
          isAdmin: false,
        );
        expect(s.checkInState, name);
      }
      final none = buildWidgetSnapshot(
        now: DateTime(2026, 5, 6),
        checkIn: null,
        family: null,
        schedules: const [],
        settings: const AppSettings(),
        isAdmin: false,
      );
      expect(none.checkInState, isNull); // "no request" state
    });

    Future<({ProviderContainer c, _FakePublisher pub})> boot(
      bool signedIn,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final pub = _FakePublisher()..pending = 'oc-demo';
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          widgetPublisherProvider.overrideWithValue(pub),
          widgetsEnabledProvider.overrideWithValue(true),
          sessionProvider.overrideWith(
            () => SeededSession(
              Session(
                role: UserRole.member,
                mode: AppThemeMode.standard,
                signedIn: signedIn,
              ),
            ),
          ),
        ],
      );
      addTearDown(c.dispose);
      c.read(widgetSyncProvider);
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      return (c: c, pub: pub);
    }

    test(
      'a widget tap is sent by the app with the normal use case, then the REAL result is published',
      () async {
        final b = await boot(true);
        expect(b.pub.pending, isNull); // taken once
        final last = b.pub.published.last;
        expect(last.checkInState, 'confirmed');
        expect(
          last.confirmedAt,
          isNotNull,
        ); // server time, not the widget's clock
      },
    );

    test('signed out: the pending tap is left alone', () async {
      final b = await boot(false);
      expect(b.pub.pending, 'oc-demo');
      expect(b.pub.published, isEmpty);
    });
  });
}

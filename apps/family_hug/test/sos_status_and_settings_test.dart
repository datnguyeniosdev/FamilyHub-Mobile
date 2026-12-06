import 'package:core/core.dart';
import 'package:design_system/design_system.dart' hide Text;
import 'package:flutter/material.dart' show Switch;
import 'package:family_hug/app/providers.dart';
import 'package:family_hug/features/family/data/in_memory_family_repository.dart';
import 'package:family_hug/features/members/data/in_memory_members_repository.dart';
import 'package:family_hug/features/subscription/data/http_entitlements_repository.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:family_hug/features/sos/data/sos_settings_api.dart';
import 'package:family_hug/features/sos/domain/send_sos.dart';
import 'package:family_hug/features/sos/domain/sos_status.dart';
import 'package:family_hug/features/sos/presentation/sos_controller.dart';
import 'package:family_hug/shared/api/api_client.dart';
import 'package:family_hug/shared/api/family_resolver.dart';
import 'package:family_hug/shared/phone_dialer.dart';
import 'package:family_hug/shared/push/local_sos_presenter.dart';
import 'package:family_hug/shared/push/sos_thread.dart';
import 'package:native_services/native_services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

class _Dialer implements PhoneDialer {
  final dialed = <String>[];
  @override
  Future<bool> dial(String number) async {
    dialed.add(number);
    return true;
  }
}

/// SOS repository that also reports a scripted status (server mode).
class _Repo implements SosRepository, SosStatusSource {
  SosStatus status0 = const SosStatus(state: 'active', tier: 1, attempt: 1);
  int polls = 0;
  @override
  Future<Result<SosReceipt>> send() async =>
      Ok(SosReceipt('req-1', DateTime(2026, 12, 6, 9)));
  @override
  Future<Result<SosStatus>> status(String requestId) async {
    polls++;
    return Ok(status0);
  }
}

class _Tokens implements TokenStore {
  @override
  String? access;
  @override
  String? refresh;
  @override
  Future<void> save(String a, String r) async {}
  @override
  Future<void> clear() async {}
}

/// Scripted settings server (no network).
class _Settings extends SosSettingsApi {
  _Settings()
    : super(
        ApiClient(baseUrl: 'http://127.0.0.1:1', tokens: _Tokens()),
        FamilyResolver(
          ApiClient(baseUrl: 'http://127.0.0.1:1', tokens: _Tokens()),
        ),
      );
  SosPolicy policy0 = const SosPolicy(
    intervalSeconds: 180,
    escalateToNearby: false,
  );
  final contacts0 = <SosContact>[];
  final consent = <String>{};
  String? accepted;
  bool failAccept = false;

  @override
  Future<Result<SosPolicy>> policy(String f) async => Ok(
    SosPolicy(
      intervalSeconds: policy0.intervalSeconds,
      escalateToNearby: policy0.escalateToNearby,
      locationLabel: policy0.locationLabel,
      consentedMemberIds: [...consent],
    ),
  );
  @override
  Future<Result<SosPolicy>> setPolicy(String f, SosPolicy p) async {
    policy0 = p;
    return policy(f);
  }

  @override
  Future<Result<void>> setConsent(
    String f,
    String m, {
    required bool agreed,
  }) async {
    agreed ? consent.add(m) : consent.remove(m);
    return const Ok(null);
  }

  @override
  Future<Result<SosContact>> addContact(String f, String name) async {
    final c = SosContact(
      id: 'c${contacts0.length + 1}',
      name: name.trim(),
      status: 'invited',
      code: 'ABCD1234',
    );
    contacts0.add(SosContact(id: c.id, name: c.name, status: 'invited'));
    return Ok(c);
  }

  @override
  Future<Result<List<SosContact>>> contacts(String f) async =>
      Ok([...contacts0]);
  @override
  Future<Result<void>> revokeContact(String id) async {
    contacts0.removeWhere((c) => c.id == id);
    return const Ok(null);
  }

  @override
  Future<Result<void>> acceptRole(String code) async {
    if (failAccept) return const Err(ExpiredFailure());
    accepted = code;
    return const Ok(null);
  }
}

/// apiEnabled switches every repository to HTTP; keep the roster/family on the demo data so only the SOS pieces are under test.
final _demoData = [
  entitlementsRepositoryProvider.overrideWithValue(const DemoEntitlementsRepository()),
  membersRepositoryProvider.overrideWith(
    (ref) => InMemoryMembersRepository(ref.watch(rosterProvider)),
  ),
  familyRepositoryProvider.overrideWith(
    (ref) => InMemoryFamilyRepository(
      ref.watch(clockProvider),
      ref.watch(rosterProvider),
    ),
  ),
];

const _admin = Session(role: UserRole.admin, mode: AppThemeMode.standard);
const _member = Session(role: UserRole.member, mode: AppThemeMode.standard);

void main() {
  helperTests();
  group('SOS status line (server mode)', () {
    testWidgets(
      'follows the request in place and offers the 115 call only when nobody answered',
      (t) async {
        final repo = _Repo();
        final dialer = _Dialer();
        final h = await openApp(
          t,
          session: _member,
          route: '/emergency',
          overrides: [
            sosRepositoryProvider.overrideWithValue(repo),
            dialerProvider.overrideWithValue(dialer),
            sosStatusIntervalProvider.overrideWithValue(
              const Duration(seconds: 1),
            ),
          ],
        );
        expect(find.text('Đã gửi cho người thân'), findsNothing);
        await tapText(t, 'Cần giúp');
        expect(h.path, '/emergency'); // in place
        expect(find.text('Đã gửi cho người thân'), findsOneWidget);
        expect(
          find.text('Gọi 115'),
          findsOneWidget,
        ); // only the permanent one at the top

        repo.status0 = const SosStatus(state: 'active', tier: 1, attempt: 2);
        await settle(t, rounds: 3);
        expect(find.text('Đã gửi lần 2, chưa ai nhận tin'), findsOneWidget);

        repo.status0 = const SosStatus(
          state: 'active',
          tier: 2,
          attempt: 2,
          unanswered: true,
        );
        await settle(t, rounds: 3);
        expect(
          find.text('Chưa ai nhận tin. Hãy gọi trực tiếp hoặc gọi 115'),
          findsOneWidget,
        );
        expect(
          find.text('Gọi 115'),
          findsNWidgets(2),
        ); // the suggestion appears
        await t.tap(find.text('Gọi 115').last);
        expect(dialer.dialed, ['115']);

        repo.status0 = const SosStatus(
          state: 'acknowledged',
          tier: 2,
          attempt: 2,
          unanswered: true,
        );
        await settle(t, rounds: 3);
        expect(find.text('Có người đã nhận tin'), findsOneWidget);
        expect(
          find.textContaining('đang đến'),
          findsNothing,
        ); // never promises help
        final seen = repo.polls;
        await settle(t, rounds: 3);
        expect(
          repo.polls,
          seen,
          reason: 'stops polling once nobody needs to be waited for',
        );
      },
    );

    testWidgets(
      'without a status source (offline demo) the screen is unchanged',
      (t) async {
        await openApp(t, session: _member, route: '/emergency');
        await tapText(t, 'Cần giúp');
        expect(find.text('Đã báo gia đình'), findsOneWidget);
        expect(find.text('Đã gửi cho người thân'), findsNothing);
      },
    );
  });

  group('Nearby-helper settings (server mode)', () {
    testWidgets(
      'organizer: switch on, save in place, consent per person, helper with one-time code',
      (t) async {
        final api = _Settings();
        await openApp(
          t,
          session: _admin,
          route: '/settings/sos-escalation',
          overrides: [
            apiEnabledProvider.overrideWithValue(true),
            sosSettingsApiProvider.overrideWithValue(api),
            ..._demoData,
          ],
        );
        expect(find.textContaining('Không dùng vị trí GPS'), findsOneWidget);
        expect(
          find.textContaining('không phải dịch vụ cấp cứu'),
          findsOneWidget,
        );
        // off by default: no interval picker yet
        expect(find.text('5 phút'), findsNothing);
        await t.tap(find.byType(Switch).first);
        await settle(t);
        expect(find.text('5 phút'), findsOneWidget);
        await t.tap(find.text('5 phút'));
        await settle(t);
        await tapButton(t, 'Lưu');
        expect(find.text('Đã lưu'), findsOneWidget);
        expect(
          (api.policy0.escalateToNearby, api.policy0.intervalSeconds),
          (true, 300),
        );

        // consent: one switch per person who is looked after
        expect(find.text('Chưa đồng ý'), findsWidgets);
        await t.ensureVisible(find.byType(Switch).at(1));
        await t.tap(find.byType(Switch).at(1));
        await settle(t);
        expect(api.consent, hasLength(1));
        expect(find.text('Đã đồng ý'), findsOneWidget);

        // helper: added, shows the one-time code, can be removed
        await typeInto(t, 'Tên người hỗ trợ', 'Cô Lan');
        await tapButton(t, 'Thêm người hỗ trợ');
        expect(find.text('ABCD1234'), findsOneWidget);
        expect(find.text('Chờ họ nhận vai trò'), findsOneWidget);
        expect(api.contacts0.single.name, 'Cô Lan');
      },
    );

    testWidgets(
      'helper screen: accept with a code, or a plain error for a bad one',
      (t) async {
        final api = _Settings()..failAccept = true;
        await openApp(
          t,
          session: _admin,
          route: '/settings/sos-helper',
          overrides: [
            apiEnabledProvider.overrideWithValue(true),
            sosSettingsApiProvider.overrideWithValue(api),
            ..._demoData,
          ],
        );
        expect(
          find.textContaining('không phải dịch vụ cấp cứu'),
          findsOneWidget,
        );
        await typeInto(t, 'Mã 8 ký tự', 'WRONG123');
        await tapButton(t, 'Nhận vai trò');
        expect(find.textContaining('Mã không dùng được'), findsOneWidget);
        expect(api.accepted, isNull);
        api.failAccept = false;
        await tapButton(t, 'Nhận vai trò');
        expect(api.accepted, 'WRONG123');
        expect(find.text('Đã nhận vai trò'), findsOneWidget);
      },
    );

    testWidgets(
      'offline demo: screens explain they need the server; profile hides the entries',
      (t) async {
        await openApp(t, session: _admin, route: '/settings/sos-escalation');
        expect(find.text('Cần kết nối máy chủ'), findsOneWidget);
        await openApp(t, session: _admin, route: '/profile');
        expect(find.text('Người hỗ trợ gần'), findsNothing);
      },
    );

    testWidgets(
      'profile shows the entries in server mode (organizer: both, others: only the helper role)',
      (t) async {
        await openApp(
          t,
          session: _admin,
          route: '/profile',
          overrides: [apiEnabledProvider.overrideWithValue(true), ..._demoData],
        );
        expect(find.text('Người hỗ trợ gần'), findsOneWidget);
        expect(find.text('Tôi là người hỗ trợ gần'), findsOneWidget);
      },
    );
  });
}

class _HelperApi extends _Settings {
  HelperInfo info = const HelperInfo(requestId: 'r1', memberName: 'Bà Lan', state: 'active', locationLabel: '12 Nguyễn Trãi, tầng 3');
  bool gone = false;
  bool ackFails = false;
  int acks = 0;
  @override
  Future<Result<HelperInfo>> helperInfo(String id) async => gone ? const Err(NotFoundFailure()) : Ok(info);
  @override
  Future<Result<void>> acknowledge(String id) async {
    if (ackFails) return const Err(NetworkFailure());
    acks++;
    return const Ok(null);
  }
}

// A helper may belong to no family at all: the guard must not bounce them to family setup.
const _noFamily = Session(role: UserRole.admin, mode: AppThemeMode.standard, hasFamily: false);

void helperTests() {
  group('Helper request screen', () {
    testWidgets('shows who needs help and where, acknowledges in place, never promises help; reachable without a family', (t) async {
      final api = _HelperApi();
      final dialer = _Dialer();
      final h = await openApp(
        t,
        session: _noFamily,
        route: '/helper/request/r1',
        overrides: [apiEnabledProvider.overrideWithValue(true), sosSettingsApiProvider.overrideWithValue(api), dialerProvider.overrideWithValue(dialer), ..._demoData],
      );
      expect(h.path, '/helper/request/r1'); // not redirected to family setup
      expect(find.text('Bà Lan'), findsOneWidget);
      expect(find.text('12 Nguyễn Trãi, tầng 3'), findsOneWidget);
      expect(find.textContaining('không phải dịch vụ cấp cứu'), findsOneWidget);
      expect(find.textContaining('đang đến'), findsNothing);
      await tapButton(t, 'Tôi đã nhận tin');
      expect(h.path, '/helper/request/r1'); // in place
      expect(find.text('Đã xác nhận'), findsOneWidget);
      expect(api.acks, 1);
      expect(find.textContaining('không có nghĩa là bạn phải đến'), findsOneWidget);
      await t.tap(find.text('Gọi 115'));
      expect(dialer.dialed, ['115']);
    });

    testWidgets('a failed acknowledgement can be retried; a closed request has no acknowledge button', (t) async {
      final api = _HelperApi()..ackFails = true;
      await openApp(
        t,
        session: _noFamily,
        route: '/helper/request/r1',
        overrides: [apiEnabledProvider.overrideWithValue(true), sosSettingsApiProvider.overrideWithValue(api), ..._demoData],
      );
      await tapButton(t, 'Tôi đã nhận tin');
      expect(find.textContaining('Chưa gửi được xác nhận'), findsOneWidget);
      expect(find.text('Đã xác nhận'), findsNothing);
      api.ackFails = false;
      await tapButton(t, 'Tôi đã nhận tin');
      expect(find.text('Đã xác nhận'), findsOneWidget);

      final closed = _HelperApi()..info = const HelperInfo(requestId: 'r1', memberName: 'Bà Lan', state: 'cancelled');
      await openApp(
        t,
        session: _noFamily,
        route: '/helper/request/r1',
        overrides: [apiEnabledProvider.overrideWithValue(true), sosSettingsApiProvider.overrideWithValue(closed), ..._demoData],
      );
      expect(find.textContaining('Không cần giúp nữa'), findsOneWidget);
      expect(find.text('Tôi đã nhận tin'), findsNothing);
    });

    testWidgets('a request not addressed to this person says so', (t) async {
      final api = _HelperApi()..gone = true;
      await openApp(
        t,
        session: _noFamily,
        route: '/helper/request/zzz',
        overrides: [apiEnabledProvider.overrideWithValue(true), sosSettingsApiProvider.overrideWithValue(api), ..._demoData],
      );
      expect(find.text('Yêu cầu này không còn dành cho bạn'), findsOneWidget);
    });

    testWidgets('a signed-in adult without a family can reach the helper-role screen', (t) async {
      final h = await openApp(
        t,
        session: _noFamily,
        route: '/settings/sos-helper',
        overrides: [apiEnabledProvider.overrideWithValue(true), sosSettingsApiProvider.overrideWithValue(_HelperApi()), ..._demoData],
      );
      expect(h.path, '/settings/sos-helper');
      expect(find.text('Nhận vai trò'), findsOneWidget);
    });
  });

  group('SOS notification text and routing', () {
    test('alert texts carry no personal data; helper and family are routed to different screens', () async {
      final port = _Port();
      final p = LocalSosPresenter(port);
      await p.showAlert(notificationId: 7, requestId: 'req-9', helper: true);
      await p.showAlert(notificationId: 8, requestId: 'req-9', helper: false);
      await p.showCancelled(notificationId: 7);
      for (final c in port.calls) {
        expect(c, isNot(contains('Bà')));
        expect(c, isNot(contains('Nguyễn')));
      }
      expect(port.calls.first, contains('helper=true'));
      expect(port.calls[2], startsWith('cancelled id=7'));
      expect(routeForSosTap(const SosNotificationTap(requestId: 'req-9', helper: true)), '/helper/request/req-9');
      expect(routeForSosTap(const SosNotificationTap(requestId: 'req-9', helper: false)), '/sos/incoming/sos:req-9');
    });

    test('an alert and its cancellation use the SAME notification id (replace, not stack)', () async {
      final port = _Port();
      final h = RemoteSosHandler(SosThreadTracker(_MemStore()), LocalSosPresenter(port));
      await h.onMessage({'category': 'emergency_request', 'thread': 'sos:r1', 'seq': '10', 'request_id': 'r1'});
      await h.onMessage({'category': 'emergency_cancelled', 'thread': 'sos:r1', 'seq': '11', 'request_id': 'r1'});
      await h.onMessage({'category': 'emergency_request', 'thread': 'sos:r1', 'seq': '9', 'request_id': 'r1'}); // late, ignored
      expect(port.calls, hasLength(2));
      expect(port.calls[0].split(' ')[1], port.calls[1].split(' ')[1]); // same id
      expect(port.calls[1], startsWith('cancelled'));
    });
  });
}

class _MemStore implements SeqStore {
  final m = <String, int>{};
  @override
  int? get(String t) => m[t];
  @override
  Future<void> put(String t, int s) async => m[t] = s;
}

class _Port implements SosNotificationPort {
  final calls = <String>[];
  @override
  Stream<SosNotificationTap> get sosTaps => const Stream.empty();
  @override
  Future<void> showSosAlert({required int id, required String requestId, required bool helper, required String title, required String body}) async =>
      calls.add('alert id=$id req=$requestId helper=$helper "$title" "$body"');
  @override
  Future<void> showSosCancelled({required int id, required String title, required String body}) async => calls.add('cancelled id=$id "$title" "$body"');
}

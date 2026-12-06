import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:family_hug/features/checkin/data/http_checkin_repository.dart';
import 'package:family_hug/features/checkin/domain/occurrence.dart';
import 'package:family_hug/shared/api/api_client.dart';
import 'package:family_hug/shared/api/push_registrar.dart';
import 'package:native_services/native_services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Tokens implements TokenStore {
  _Tokens([this.access, this.refresh]);
  @override
  String? access;
  @override
  String? refresh;
  @override
  Future<void> save(String a, String r) async {
    access = a;
    refresh = r;
  }

  @override
  Future<void> clear() async {
    access = null;
    refresh = null;
  }
}

/// A tiny fake of the Family Hug server so the client logic is tested without the real backend.
class _Fake {
  late HttpServer server;
  final seen = <String>[]; // "METHOD path auth idem"
  int refreshCalls = 0;
  bool refreshOk = true;
  Future<void> Function(HttpRequest, String body)? handler;

  Future<String> start() async {
    server = await HttpServer.bind('127.0.0.1', 0);
    server.listen((req) async {
      final body = await utf8.decoder.bind(req).join();
      seen.add(
        '${req.method} ${req.uri.path} ${req.headers.value('authorization') ?? '-'} ${req.headers.value('idempotency-key') ?? '-'}',
      );
      if (req.uri.path == '/v1/auth/refresh') {
        refreshCalls++;
        await Future<void>.delayed(const Duration(milliseconds: 50));
        if (!refreshOk)
          return _json(req, 401, {
            'error': {
              'code': 'REFRESH_TOKEN_REUSED',
              'message': 'x',
              'request_id': 'r',
            },
          });
        return _json(req, 200, {'access_token': 'A2', 'refresh_token': 'R2'});
      }
      await handler!(req, body);
    });
    return 'http://127.0.0.1:${server.port}';
  }

  static Future<void> _json(HttpRequest req, int status, Object body) async {
    req.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body));
    await req.response.close();
  }
}

Future<void> _reply(HttpRequest r, int s, Object b) => _Fake._json(r, s, b);

void main() {
  late _Fake fake;
  late String base;
  setUp(() async {
    fake = _Fake();
    base = await fake.start();
  });
  tearDown(() => fake.server.close(force: true));

  test('adds the bearer token and returns decoded JSON', () async {
    fake.handler = (r, _) => _reply(r, 200, {'ok': true});
    final api = ApiClient(baseUrl: base, tokens: _Tokens('A1', 'R1'));
    expect((await api.get('/me'))!['ok'], true);
    expect(fake.seen.single, 'GET /v1/me Bearer A1 -');
  });

  test('keeps the query string of a path', () async {
    fake.handler = (r, _) =>
        _reply(r, 200, {'q': r.uri.queryParameters['limit'], 'p': r.uri.path});
    final api = ApiClient(baseUrl: base, tokens: _Tokens('A1', 'R1'));
    final j = (await api.get('/families/x/events?limit=200'))!;
    expect((j['p'], j['q']), ('/v1/families/x/events', '200'));
  });

  test(
    '401 rotates the refresh token once and retries; concurrent calls share one refresh',
    () async {
      fake.handler = (r, _) => r.headers.value('authorization') == 'Bearer A2'
          ? _reply(r, 200, {'ok': true})
          : _reply(r, 401, {
              'error': {
                'code': 'UNAUTHORIZED',
                'message': 'x',
                'request_id': 'r',
              },
            });
      final t = _Tokens('A1', 'R1');
      final api = ApiClient(baseUrl: base, tokens: t);
      final rs = await Future.wait([
        api.get('/me'),
        api.get('/families'),
        api.get('/notifications'),
      ]);
      expect(rs.every((e) => e!['ok'] == true), isTrue);
      expect(
        fake.refreshCalls,
        1,
        reason: 'a rotated token must never be presented twice',
      );
      expect((t.access, t.refresh), ('A2', 'R2'));
    },
  );

  test('refresh failure clears tokens and signals sign-out', () async {
    fake.refreshOk = false;
    fake.handler = (r, _) => _reply(r, 401, {
      'error': {'code': 'UNAUTHORIZED', 'message': 'x', 'request_id': 'r'},
    });
    final t = _Tokens('A1', 'R1');
    var signedOut = 0;
    final api = ApiClient(baseUrl: base, tokens: t)
      ..onSignedOut = () => signedOut++;
    await expectLater(api.get('/me'), throwsA(isA<ApiException>()));
    expect(t.access, isNull);
    expect(signedOut, 1);
  });

  test(
    'error codes map to domain failures; unreachable server is a NetworkFailure',
    () async {
      expect(
        failureFor(const ApiException(404, 'NOT_FOUND')),
        isA<NotFoundFailure>(),
      );
      expect(
        failureFor(const ApiException(409, 'OCCURRENCE_EXPIRED')),
        isA<ExpiredFailure>(),
      );
      expect(
        failureFor(const ApiException(409, 'OCCURRENCE_NOT_DUE')),
        isA<ValidationFailure>(),
      );
      expect(
        failureFor(const ApiException(401, 'INVALID_CREDENTIALS')),
        isA<PermissionFailure>(),
      );
      final dead = ApiClient(
        baseUrl: 'http://127.0.0.1:1',
        tokens: _Tokens(),
        timeout: const Duration(seconds: 2),
      );
      expect(
        await guard(() => dead.get('/me')),
        isA<Err<Map<String, dynamic>?>>().having(
          (e) => e.failure,
          'failure',
          isA<NetworkFailure>(),
        ),
      );
    },
  );

  test(
    'check-in: occurrence id is the idempotency key; result is the SERVER time',
    () async {
      fake.handler = (r, body) async {
        final j = jsonDecode(body) as Map<String, dynamic>;
        expect(j['source'], 'app');
        await _reply(r, 200, {
          'checkin_id': 'c',
          'occurrence_id': j['occurrence_id'],
          'state': 'confirmed',
          'accepted_at': '2026-12-05T01:02:03Z',
          'duplicate': false,
        });
      };
      final repo = HttpCheckInRepository(
        ApiClient(baseUrl: base, tokens: _Tokens('M1', 'R')),
      );
      const id = '11111111-1111-4111-8111-111111111111';
      final r = await repo.confirm(id);
      expect(
        (r as Ok<DateTime>).value.toUtc(),
        DateTime.utc(2026, 12, 5, 1, 2, 3),
      );
      expect(fake.seen.single, 'POST /v1/member/checkins Bearer M1 $id');
    },
  );

  test('check-in: server states map to the app statuses', () async {
    Future<Occurrence> fetch(String state) async {
      fake.handler = (r, _) => _reply(r, 200, {
        'id': 'o',
        'type': 'medication',
        'title': null,
        'state': state,
        'recipients': ['Hà'],
        'scheduled_at': '2026-12-05T06:00:00Z',
        'due_at': '2026-12-05T06:30:00Z',
        'confirmed_at': state.contains('confirmed')
            ? '2026-12-05T06:10:00Z'
            : null,
      });
      final r = await HttpCheckInRepository(
        ApiClient(baseUrl: base, tokens: _Tokens('M', 'R')),
      ).fetch('o');
      return (r as Ok<Occurrence>).value;
    }

    expect((await fetch('scheduled')).status, OccurrenceStatus.notDue);
    expect((await fetch('scheduled')).dueLabel, isNotNull);
    expect((await fetch('pending')).status, OccurrenceStatus.pending);
    expect(
      (await fetch('overdue')).status,
      OccurrenceStatus.pending,
      reason: 'late confirmation is still allowed',
    );
    expect((await fetch('late_confirmed')).status, OccurrenceStatus.confirmed);
    expect((await fetch('expired')).status, OccurrenceStatus.expired);
    expect((await fetch('skipped')).status, OccurrenceStatus.cancelled);
    expect((await fetch('pending')).question, 'Bạn đã uống thuốc chưa?');
  });

  test(
    'push registrar: needs a session, sends each token once, retries after a failure, follows rotation',
    () async {
      var fail = true;
      final bodies = <Map<String, dynamic>>[];
      fake.handler = (r, body) async {
        bodies.add(jsonDecode(body) as Map<String, dynamic>);
        if (fail)
          return _reply(r, 503, {
            'error': {'code': 'INTERNAL', 'message': 'x', 'request_id': 'r'},
          });
        r.response.statusCode = 204;
        await r.response.close();
      };
      final t = _Tokens();
      final src = _Source('fcm-1');
      final reg = PushRegistrar(
        ApiClient(baseUrl: base, tokens: t),
        src,
        platform: () => 'android',
      );
      expect(await reg.sync(), isFalse, reason: 'no session yet');
      expect(bodies, isEmpty);
      t.access = 'A1';
      t.refresh = 'R1';
      expect(
        await reg.sync(),
        isFalse,
        reason: 'server down: not marked registered',
      );
      fail = false;
      expect(await reg.sync(), isTrue);
      expect(await reg.sync(), isTrue);
      expect(
        bodies.where((b) => b['token'] == 'fcm-1'),
        hasLength(2),
        reason: 'one failed + one successful call; no repeat once registered',
      );
      expect(bodies.last, {'token': 'fcm-1', 'platform': 'android'});
      reg.listen();
      src.emit('fcm-2');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(bodies.last['token'], 'fcm-2');
      reg.reset();
      await reg.dispose();
    },
  );
}

class _Source implements PushTokenSource {
  _Source(this._t);
  final String _t;
  final _c = StreamController<String>.broadcast();
  void emit(String t) => _c.add(t);
  @override
  Future<String?> current() async => _t;
  @override
  Stream<String> get changes => _c.stream;
}

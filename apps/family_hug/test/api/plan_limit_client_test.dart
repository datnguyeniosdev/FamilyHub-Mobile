import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:family_hug/features/subscription/data/http_entitlements_repository.dart';
import 'package:family_hug/features/subscription/domain/entitlements.dart';
import 'package:family_hug/shared/api/api_client.dart';
import 'package:flutter_test/flutter_test.dart';

class _Tokens implements TokenStore {
  @override
  String? access = 'A';
  @override
  String? refresh = 'R';
  @override
  Future<void> save(String a, String r) async {}
  @override
  Future<void> clear() async {}
}

void main() {
  test('the HTTP client keeps the error details and the entitlements repository reads limits, usage and the plan comparison', () async {
    final server = await HttpServer.bind('127.0.0.1', 0);
    addTearDown(() => server.close(force: true));
    server.listen((req) async {
      req.response.headers.contentType = ContentType.json;
      if (req.uri.path.endsWith('/entitlements')) {
        req.response.write(jsonEncode({
          'plan': 'free', 'status': 'active', 'expires_at': null, 'max_families': 1, 'max_members': 2, 'history_days': 30,
          'families_used': 1, 'members_used': 2,
          'plans': {'free': {'max_families': 1, 'max_members': 2, 'history_days': 30}, 'family_plus': {'max_families': 5, 'max_members': 20, 'history_days': 0}},
        }));
      } else {
        req.response.statusCode = 403;
        req.response.write(jsonEncode({'error': {'code': 'PLAN_LIMIT_REACHED', 'message': 'x', 'request_id': 'r', 'details': {'limit': 'families', 'max': 1, 'used': 1, 'plan': 'free'}}}));
      }
      await req.response.close();
    });
    final api = ApiClient(baseUrl: 'http://127.0.0.1:${server.port}', tokens: _Tokens());
    final e = (await HttpEntitlementsRepository(api).current() as Ok<Entitlements>).value;
    expect((e.plan, e.limits.maxMembers, e.membersUsed, e.familiesUsed, e.isPlus), ('free', 2, 2, 1, false));
    expect(e.plans['family_plus']!.maxMembers, 20);
    final r = await guard(() => api.post('/families', body: {'name': 'x'}));
    expect(((r as Err).failure as PlanLimitFailure).limit, 'families');
  });

}

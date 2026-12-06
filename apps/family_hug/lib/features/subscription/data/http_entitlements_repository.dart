import 'package:core/core.dart';

import '../../../shared/api/api_client.dart';
import '../domain/entitlements.dart';

class HttpEntitlementsRepository implements EntitlementsRepository {
  HttpEntitlementsRepository(this._api);
  final ApiClient _api;

  static PlanLimits _limits(Map<String, dynamic> j) => PlanLimits(
    maxFamilies: (j['max_families'] as num).toInt(),
    maxMembers: (j['max_members'] as num).toInt(),
    historyDays: (j['history_days'] as num).toInt(),
  );

  @override
  Future<Result<Entitlements>> current() => guard(() async {
    final j = (await _api.get('/subscriptions/entitlements'))!;
    final plans = (j['plans'] as Map<String, dynamic>?) ?? const {};
    return Entitlements(
      plan: j['plan'] as String,
      limits: _limits(j),
      familiesUsed: (j['families_used'] as num).toInt(),
      membersUsed: (j['members_used'] as num).toInt(),
      plans: {for (final e in plans.entries) e.key: _limits(e.value as Map<String, dynamic>)},
      expiresAt: j['expires_at'] == null ? null : DateTime.parse(j['expires_at'] as String).toLocal(),
    );
  });
}

/// Offline demo: no plan limits (the demo roster has more people than the free plan allows).
class DemoEntitlementsRepository implements EntitlementsRepository {
  const DemoEntitlementsRepository();
  @override
  Future<Result<Entitlements>> current() async => const Ok(
    Entitlements(plan: 'family_plus', limits: PlanLimits(maxFamilies: 5, maxMembers: 0, historyDays: 0), familiesUsed: 1, membersUsed: 0),
  );
}

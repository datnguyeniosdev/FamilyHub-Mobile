import 'package:core/core.dart';

class PlanLimits {
  const PlanLimits({required this.maxFamilies, required this.maxMembers, required this.historyDays});
  final int maxFamilies;

  /// Managed member profiles per family; 0 = unlimited.
  final int maxMembers;

  /// 0 = unlimited.
  final int historyDays;
}

/// What the account's plan allows and what it uses now. Always from the server (the app never decides entitlements).
class Entitlements {
  const Entitlements({
    required this.plan,
    required this.limits,
    required this.familiesUsed,
    required this.membersUsed,
    this.plans = const {},
    this.expiresAt,
  });
  final String plan; // free | family_plus
  final PlanLimits limits;
  final int familiesUsed;
  final int membersUsed;
  final Map<String, PlanLimits> plans;
  final DateTime? expiresAt;

  bool get isPlus => plan == 'family_plus';
  String get title => isPlus ? 'Family Plus' : 'Miễn phí';
}

abstract interface class EntitlementsRepository {
  Future<Result<Entitlements>> current();
}

/// Starts a store purchase. Real implementations need the store product catalog and server-side verification
/// (`POST /subscriptions/verify`, not available yet), so the default says so instead of pretending.
abstract interface class PurchaseGateway {
  bool get available;
  Future<Result<void>> purchase();
}

class UnavailablePurchaseGateway implements PurchaseGateway {
  const UnavailablePurchaseGateway();
  @override
  bool get available => false;
  @override
  Future<Result<void>> purchase() async => const Err(UnknownFailure('purchase_unavailable'));
}

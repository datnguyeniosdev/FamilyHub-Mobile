import 'package:core/core.dart';
import 'package:design_system/design_system.dart' hide Text;
import 'package:family_hug/app/providers.dart';
import 'package:family_hug/features/family/data/in_memory_family_repository.dart';
import 'package:family_hug/features/members/data/in_memory_members_repository.dart';
import 'package:family_hug/features/members/domain/members.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:family_hug/features/subscription/data/http_entitlements_repository.dart';
import 'package:family_hug/features/subscription/domain/entitlements.dart';
import 'package:family_hug/shared/api/api_client.dart' show ApiException, failureFor;
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Members repository whose add() is refused by the plan.
class _LimitedMembers extends InMemoryMembersRepository {
  _LimitedMembers(super.roster) : super(latency: Duration.zero);
  @override
  Future<Result<Member>> add(String familyId, {required String name, required String phone, required UserRole role, required AppThemeMode mode}) async =>
      const Err(PlanLimitFailure('members', max: 2, used: 2));
}

class _Ent implements EntitlementsRepository {
  _Ent(this.e);
  final Entitlements e;
  @override
  Future<Result<Entitlements>> current() async => Ok(e);
}

const _free = Entitlements(
  plan: 'free',
  limits: PlanLimits(maxFamilies: 1, maxMembers: 2, historyDays: 30),
  familiesUsed: 1,
  membersUsed: 2,
  plans: {
    'free': PlanLimits(maxFamilies: 1, maxMembers: 2, historyDays: 30),
    'family_plus': PlanLimits(maxFamilies: 5, maxMembers: 20, historyDays: 0),
  },
);

const _admin = Session(role: UserRole.admin, mode: AppThemeMode.standard);

void main() {
  test('PLAN_LIMIT_REACHED becomes a PlanLimitFailure with the server details', () {
    final f = failureFor(const ApiException(403, 'PLAN_LIMIT_REACHED', 'r', {'limit': 'members', 'max': 2, 'used': 2, 'plan': 'free'}));
    expect(f, isA<PlanLimitFailure>());
    f as PlanLimitFailure;
    expect((f.limit, f.max, f.used), ('members', 2, 2));
    expect((failureFor(const ApiException(403, 'PLAN_LIMIT_REACHED')) as PlanLimitFailure).limit, 'unknown'); // no details: still a plan failure
    expect(failureFor(const ApiException(403, 'FORBIDDEN')), isA<PermissionFailure>());
  });

  testWidgets('adding a member over the plan limit shows an in-place banner with the upgrade, not a vanishing toast', (t) async {
    final h = await openApp(
      t,
      session: _admin,
      route: '/admin/members/add',
      overrides: [
        membersRepositoryProvider.overrideWith((ref) => _LimitedMembers(ref.watch(rosterProvider))),
        familyRepositoryProvider.overrideWith((ref) => InMemoryFamilyRepository(ref.watch(clockProvider), ref.watch(rosterProvider))),
        entitlementsRepositoryProvider.overrideWithValue(_Ent(_free)),
      ],
    );
    await typeInto(t, 'Tên gọi', 'Chú Tư');
    await typeInto(t, 'Số điện thoại', '0912345678');
    await tapButton(t, 'Thêm');
    expect(h.path, '/admin/members/add'); // stayed on the form
    expect(find.textContaining('chỉ có tối đa 2 thành viên'), findsOneWidget);
    await tapButton(t, 'Xem gói Family Plus');
    expect(h.path, '/settings/upgrade');
    expect(find.text('Miễn phí'), findsWidgets);
    expect(find.textContaining('Thành viên trong gia đình đông nhất: 2/2'), findsOneWidget);
    expect(find.textContaining('Đến 5 gia đình'), findsOneWidget);
    expect(find.textContaining('luôn miễn phí'), findsOneWidget); // safety is never gated
  });

  testWidgets('upgrade screen is honest when payments are not enabled', (t) async {
    await openApp(t, session: _admin, route: '/settings/upgrade', overrides: [entitlementsRepositoryProvider.overrideWithValue(_Ent(_free))]);
    expect(find.text('Chưa mở thanh toán'), findsOneWidget);
    expect(find.textContaining('chưa được bật'), findsOneWidget);
  });

  testWidgets('a Plus account sees no upgrade button and its expiry date', (t) async {
    await openApp(
      t,
      session: _admin,
      route: '/settings/upgrade',
      overrides: [
        entitlementsRepositoryProvider.overrideWithValue(_Ent(Entitlements(
          plan: 'family_plus', limits: const PlanLimits(maxFamilies: 5, maxMembers: 20, historyDays: 0), familiesUsed: 1, membersUsed: 3, expiresAt: DateTime(2027, 1, 5),
        ))),
      ],
    );
    expect(find.text('Family Plus'), findsWidgets);
    expect(find.text('Chưa mở thanh toán'), findsNothing);
    expect(find.text('Nâng cấp Family Plus'), findsNothing);
    expect(find.textContaining('đến 5/1/2027'), findsOneWidget);
  });
}

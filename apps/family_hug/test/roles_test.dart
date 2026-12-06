import 'package:design_system/design_system.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

Session _as(UserRole r) => Session(role: r, mode: AppThemeMode.standard);

void main() {
  test('permission table (F02)', () {
    expect(UserRole.admin.canChangeRoles, isTrue);
    for (final r in [UserRole.caregiver, UserRole.guardian, UserRole.viewer]) {
      expect(r.canChangeRoles, isFalse, reason: r.name);
      expect(r.seesFamily, isTrue, reason: r.name);
    }
    expect(UserRole.member.seesFamily, isFalse);
    expect(UserRole.viewer.canManageSchedules, isFalse);
    expect(UserRole.viewer.canRemind, isFalse);
    expect(UserRole.caregiver.canManageSchedules, isTrue);
    expect(UserRole.caregiver.canAddMembers, isFalse);
    expect(UserRole.guardian.canAddMembers, isTrue);
  });

  testWidgets('viewer sees the dashboard but cannot remind, create or change', (
    t,
  ) async {
    await openApp(t, session: _as(UserRole.viewer));
    expect(find.text('Quá hạn, lâu nhất lên đầu'), findsOneWidget);
    // No action buttons on the dashboard; the Remind button in the detail is locked for a viewer.
    await openApp(t, session: _as(UserRole.viewer), route: '/admin/member/kid');
    final remind = t.widget<AppButton>(
      find.widgetWithText(AppButton, 'Nhắc nhở'),
    );
    expect(remind.onPressed, isNull);
    final h = await openApp(
      t,
      session: _as(UserRole.viewer),
      route: '/schedules/new',
    );
    expect(h.path, '/schedules');
    final m = await openApp(
      t,
      session: _as(UserRole.viewer),
      route: '/admin/members/add',
    );
    expect(m.path, '/admin/members');
    final r = await openApp(
      t,
      session: _as(UserRole.viewer),
      route: '/admin/members/kid/role',
    );
    expect(r.path, '/');
  });

  testWidgets('caregiver manages schedules but not roles or transfer', (
    t,
  ) async {
    final h = await openApp(
      t,
      session: _as(UserRole.caregiver),
      route: '/schedules/new',
    );
    expect(h.path, '/schedules/new');
    expect(
      (await openApp(
        t,
        session: _as(UserRole.caregiver),
        route: '/settings/transfer',
      )).path,
      '/',
    );
  });

  testWidgets('guardian can add members; caregiver cannot', (t) async {
    expect(
      (await openApp(
        t,
        session: _as(UserRole.guardian),
        route: '/admin/members/add',
      )).path,
      '/admin/members/add',
    );
    expect(
      (await openApp(
        t,
        session: _as(UserRole.caregiver),
        route: '/admin/members/add',
      )).path,
      '/admin/members',
    );
  });

  testWidgets(
    'only the owner sees role, remove; others edit nothing behind your back',
    (t) async {
      await openApp(
        t,
        session: _as(UserRole.caregiver),
        route: '/admin/members/kid',
      );
      expect(find.text('Xóa khỏi gia đình'), findsNothing);
      expect(find.text('Thông báo cho người này'), findsNothing);
      await openApp(t, route: '/admin/members/kid');
      expect(find.text('Thông báo cho người này'), findsOneWidget);
    },
  );

  testWidgets('a member still cannot reach any family route', (t) async {
    for (final route in ['/admin/members', '/schedules', '/inbox/overdue']) {
      final h = await openApp(t, session: _as(UserRole.member), route: route);
      expect(h.path == '/' || h.path == '/inbox', isTrue, reason: route);
    }
  });
}

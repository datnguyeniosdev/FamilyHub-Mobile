import 'package:design_system/design_system.dart';
import 'package:family_hug/features/members/domain/members.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  group('NotificationPolicy', () {
    final night = DateTime(2026, 1, 1, 23);
    final noon = DateTime(2026, 1, 1, 12);
    test('SOS always passes, even with everything off at night', () {
      const p = NotificationPrefs(
        reminders: false,
        overdueAlerts: false,
        quietHours: true,
      );
      expect(
        NotificationPolicy.shouldNotify(NotificationKind.sos, p, night),
        isTrue,
      );
    });
    test('quiet hours mute reminders and overdue only at night', () {
      const p = NotificationPrefs(quietHours: true);
      expect(
        NotificationPolicy.shouldNotify(NotificationKind.reminder, p, night),
        isFalse,
      );
      expect(
        NotificationPolicy.shouldNotify(NotificationKind.overdue, p, night),
        isFalse,
      );
      expect(
        NotificationPolicy.shouldNotify(NotificationKind.reminder, p, noon),
        isTrue,
      );
    });
    test('per-kind switches are respected', () {
      const p = NotificationPrefs(reminders: false);
      expect(
        NotificationPolicy.shouldNotify(NotificationKind.reminder, p, noon),
        isFalse,
      );
      expect(
        NotificationPolicy.shouldNotify(NotificationKind.overdue, p, noon),
        isTrue,
      );
    });
  });

  group('MemberRules', () {
    test('phone must be 10 digits starting with 0', () {
      expect(MemberRules.phone('0901234567'), isNull);
      expect(MemberRules.phone('901234567'), isNotNull);
      expect(MemberRules.phone('09012345678'), isNotNull);
    });
  });

  testWidgets('G01 lists every member with role and style; admins are marked', (
    t,
  ) async {
    await openApp(t, route: '/admin/members');
    for (final n in ['Bà Lan', 'Bé Bin', 'Mẹ Hà', 'Khoa', 'Ông Hải']) {
      expect(find.text(n), findsOneWidget);
    }
    expect(find.textContaining('Chủ nhóm ·'), findsWidgets);
    expect(find.text('Thêm thành viên'), findsOneWidget);
  });

  testWidgets(
    'G03 validates then adds; the new member shows in G01 and in the overview',
    (t) async {
      final h = await openApp(t, route: '/admin/members/add');
      await tapButton(t, 'Thêm');
      expect(find.textContaining('ít nhất 2 ký tự'), findsOneWidget);
      expect(find.textContaining('10 số'), findsOneWidget);
      await typeInto(t, 'Tên gọi', 'Chú Tư');
      await typeInto(t, 'Số điện thoại', '0912345678');
      await tapButton(t, 'Thêm');
      await settle(t);
      expect(find.text('Chú Tư'), findsOneWidget);
      h.router.go('/');
      await settle(t);
      // The overview counts the new person (a new member has no routine yet, so waiting): 6 in total.
      expect(find.text('/ 6 hoàn thành'), findsOneWidget);
      h.router.go('/admin/pending?f=pending');
      await settle(t);
      expect(find.text('Chú Tư'), findsOneWidget);
      expect(find.textContaining('Chưa có lịch xác nhận'), findsWidgets);
    },
  );

  testWidgets(
    'G02 notification switches are per person and persist while the app runs',
    (t) async {
      final h = await openApp(t, route: '/admin/members/kid');
      expect(find.text('Cảnh báo quá hạn'), findsOneWidget);
      final sw = find.byType(Switch).first;
      await t.ensureVisible(sw);
      await t.tap(sw);
      await settle(t);
      h.router.go('/admin/members/ba');
      await settle(t);
      final baFirst = t.widget<Switch>(find.byType(Switch).first);
      expect(baFirst.value, isTrue); // Bà Lan untouched
      h.router.go('/admin/members/kid');
      await settle(t);
      expect(t.widget<Switch>(find.byType(Switch).first).value, isFalse);
    },
  );

  testWidgets('G02 SOS switch is locked on', (t) async {
    await openApp(t, route: '/admin/members/kid');
    final sos = find
        .ancestor(
          of: find.textContaining('Cảnh báo Cần giúp'),
          matching: find.byType(Row),
        )
        .first;
    final sw = t.widget<Switch>(
      find.descendant(of: sos, matching: find.byType(Switch)),
    );
    expect(sw.value, isTrue);
    expect(sw.onChanged, isNull);
  });

  testWidgets('G04 promotes a member with one tap', (t) async {
    final h = await openApp(t, route: '/admin/members/kid/role');
    await tapText(t, 'Chủ nhóm');
    h.router.go('/admin/members');
    await settle(t);
    expect(find.textContaining('Chủ nhóm · Trẻ em'), findsOneWidget);
  });

  testWidgets('G04 the last admin cannot be demoted; with two admins it can', (
    t,
  ) async {
    // Nguyen family admins: me, ong. Demote ong first (ok), then me must be refused.
    final h = await openApp(t, route: '/admin/members/ong/role');
    await tapText(t, 'Thành viên');
    expect(find.textContaining('Cần ít nhất một quản trị viên'), findsNothing);
    h.router.go('/admin/members/me/role');
    await settle(t);
    await tapText(t, 'Thành viên');
    expect(
      find.textContaining('Cần ít nhất một quản trị viên'),
      findsOneWidget,
    );
    expect(h.session.role, UserRole.admin);
  });

  testWidgets(
    'G04 an admin demoting themselves also changes this device and drops admin routes',
    (t) async {
      final h = await openApp(t, route: '/admin/members/me/role');
      await tapText(t, 'Thành viên'); // ong is also admin, so allowed
      expect(h.session.role, UserRole.member);
      await settle(t);
      expect(h.path, '/'); // guard: no more /admin
    },
  );

  testWidgets('G05 style changes instantly for me and restyles the whole app', (
    t,
  ) async {
    final h = await openApp(t, route: '/settings/mode');
    await tapText(t, 'Trẻ em');
    expect(h.session.mode, AppThemeMode.kids);
    final theme = Theme.of(t.element(find.byType(Scaffold).first));
    expect(
      theme.extension<AppTokens>()!.buttonHeight,
      AppTokens.kids.buttonHeight,
    );
  });

  testWidgets(
    'G05 setting another person\'s style does not change this device',
    (t) async {
      final h = await openApp(t, route: '/admin/members/ba/mode');
      await tapText(t, 'Trẻ em');
      expect(h.session.mode, AppThemeMode.standard);
    },
  );

  testWidgets('G02 cannot delete yourself, can delete someone else', (t) async {
    final h = await openApp(t, route: '/admin/members/me');
    expect(find.text('Xóa khỏi gia đình'), findsNothing);
    h.router.go('/admin/members/teen');
    await settle(t);
    await t.scrollUntilVisible(
      find.text('Xóa khỏi gia đình'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tapText(t, 'Xóa khỏi gia đình');
    h.router.go('/admin/members');
    await settle(t);
    expect(find.text('Khoa'), findsNothing);
  });

  test(
    'Peace of Mind (default) hides confirmations, Stay Connected shows them',
    () {
      final noon = DateTime(2026, 12, 4, 12);
      const peace = NotificationPrefs();
      final stay = peace.copyWith(confirmations: true);
      expect(
        NotificationPolicy.shouldNotify(
          NotificationKind.confirmed,
          peace,
          noon,
        ),
        isFalse,
      );
      expect(
        NotificationPolicy.shouldNotify(NotificationKind.confirmed, stay, noon),
        isTrue,
      );
      // Exceptions and SOS are unaffected by the mode.
      expect(
        NotificationPolicy.shouldNotify(NotificationKind.overdue, peace, noon),
        isTrue,
      );
      expect(
        NotificationPolicy.shouldNotify(NotificationKind.sos, peace, noon),
        isTrue,
      );
    },
  );
}

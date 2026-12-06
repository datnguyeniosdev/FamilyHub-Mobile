import 'package:design_system/design_system.dart' hide Text;
import 'package:family_hug/features/session/domain/session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

Session _as(UserRole r) => Session(role: r, mode: AppThemeMode.standard);

void main() {
  for (final role in [
    UserRole.viewer,
    UserRole.admin,
    UserRole.caregiver,
    UserRole.guardian,
  ]) {
    testWidgets(
      'dashboard (${role.name}): one overview, no actions to hunt for',
      (t) async {
        final h = await openApp(t, session: _as(role));
        // The overall picture is one count and ONE status line.
        expect(find.text('/ 5 hoàn thành'), findsOneWidget);
        expect(find.byType(StatusBar), findsOneWidget);
        // No action buttons on the dashboard: they live in the person's detail.
        expect(find.text('Gọi'), findsNothing);
        expect(find.text('Nhắc'), findsNothing);
        expect(find.text('Nhắc nhở'), findsNothing);
        // Only overdue people are listed, the most overdue first.
        expect(find.text('Quá hạn, lâu nhất lên đầu'), findsOneWidget);
        expect(find.text('Bà Lan'), findsNothing);
        expect(find.text('Mẹ Hà'), findsNothing);
        expect(h.path, '/');
      },
    );
  }

  testWidgets('tap a part of the status line: its list opens', (t) async {
    final h = await openApp(t, session: _as(UserRole.viewer));
    await tapText(t, '2 xong');
    expect(h.path, '/admin/pending');
    expect(find.text('Bà Lan'), findsOneWidget);
    expect(find.text('Ông Hải'), findsOneWidget);
  });

  testWidgets(
    'tap the most overdue person: the detail has Call and Remind (Remind locked for a viewer)',
    (t) async {
      final h = await openApp(t, session: _as(UserRole.viewer));
      await tapText(t, 'Bé Bin');
      expect(h.path, '/admin/member/kid');
      expect(find.text('Gọi Bé Bin'), findsOneWidget);
      expect(find.text('Quá hạn 2 giờ 10 · Nặng'), findsOneWidget);
      final remind = t.widget<AppButton>(
        find.widgetWithText(AppButton, 'Nhắc nhở'),
      );
      expect(remind.onPressed, isNull);
      expect(find.text('Xem lịch sử'), findsOneWidget);
    },
  );

  testWidgets('admin can remind from the detail, in place', (t) async {
    final h = await openApp(
      t,
      session: _as(UserRole.admin),
      route: '/admin/member/kid',
    );
    await tapText(t, 'Nhắc nhở');
    expect(h.path, '/admin/member/kid');
    expect(find.textContaining('Đã nhắc lúc'), findsOneWidget);
  });

  testWidgets('the whole status line has one screen-reader label', (t) async {
    final handle = t.ensureSemantics();
    await openApp(t, session: _as(UserRole.admin));
    expect(
      find.bySemanticsLabel('2 hoàn thành, 1 chờ, 2 quá hạn trên tổng 5'),
      findsOneWidget,
    );
    handle.dispose();
  });
}

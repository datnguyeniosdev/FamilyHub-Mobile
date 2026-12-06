import 'package:family_hug/shared/app_tab_bar.dart';
import 'package:design_system/design_system.dart' hide Text;
import 'package:family_hug/features/session/domain/session.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

Session _as(UserRole r, [AppThemeMode m = AppThemeMode.standard]) =>
    Session(role: r, mode: m);

/// A viewer looks the same as every other family-side role: same navigation, same header, same dashboard.
/// What differs is only what it may change (buttons in the detail are locked, no create/add/role screens).
void main() {
  testWidgets('viewer has the same tab bar as an admin, and no special menu', (
    t,
  ) async {
    for (final r in [UserRole.viewer, UserRole.admin, UserRole.caregiver]) {
      await openApp(t, session: _as(r));
      expect(find.byType(AppTabBar), findsOneWidget, reason: '$r');
      for (final label in ['Trang chủ', 'Lịch', 'Gia đình', 'Cài đặt']) {
        expect(find.text(label), findsOneWidget, reason: '$r $label');
      }
      expect(find.byType(PopupMenuButton<String>), findsNothing, reason: '$r');
    }
  });

  testWidgets('viewer header = admin header (family switch, style, inbox)', (
    t,
  ) async {
    for (final r in [UserRole.viewer, UserRole.admin]) {
      await openApp(t, session: _as(r));
      expect(find.byTooltip('Kiểu giao diện'), findsOneWidget, reason: '$r');
      expect(
        find.byTooltip('Thông báo, 3 chưa đọc'),
        findsOneWidget,
        reason: '$r',
      );
      expect(find.byType(StatusBar), findsOneWidget, reason: '$r');
    }
  });

  testWidgets('viewer can walk every tab like the others', (t) async {
    final h = await openApp(t, session: _as(UserRole.viewer));
    for (final (label, path) in [
      ('Lịch', '/schedules'),
      ('Gia đình', '/admin/members'),
      ('Cài đặt', '/profile'),
      ('Trang chủ', '/'),
    ]) {
      await tapText(t, label, first: true);
      expect(h.path, path);
    }
  });

  testWidgets('viewer in Senior and Kids: same as an admin there (no bars)', (
    t,
  ) async {
    for (final m in [AppThemeMode.senior, AppThemeMode.kids]) {
      await openApp(t, session: _as(UserRole.viewer, m));
      expect(find.byType(AppTabBar), findsNothing, reason: '$m');
      expect(find.byType(PopupMenuButton<String>), findsNothing, reason: '$m');
      expect(find.byTooltip('Kiểu giao diện'), findsOneWidget, reason: '$m');
    }
  });

  testWidgets(
    'only the permissions differ: viewer is locked in the detail, admin is not',
    (t) async {
      await openApp(
        t,
        session: _as(UserRole.viewer),
        route: '/admin/member/kid',
      );
      expect(
        t
            .widget<AppButton>(find.widgetWithText(AppButton, 'Nhắc nhở'))
            .onPressed,
        isNull,
      );
      await openApp(
        t,
        session: _as(UserRole.admin),
        route: '/admin/member/kid',
      );
      expect(
        t
            .widget<AppButton>(find.widgetWithText(AppButton, 'Nhắc nhở'))
            .onPressed,
        isNotNull,
      );
    },
  );
}

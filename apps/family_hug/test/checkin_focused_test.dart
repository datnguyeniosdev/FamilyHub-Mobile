import 'package:family_hug/shared/app_tab_bar.dart';
import 'package:design_system/design_system.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  for (final mode in AppThemeMode.values) {
    testWidgets('F01 pending -> confirmed in place (${mode.name})', (t) async {
      final h = await openApp(
        t,
        session: Session(role: UserRole.member, mode: mode),
        route: '/checkin/oc-demo',
      );
      expect(h.path, '/checkin/oc-demo');
      expect(find.text('Tôi vẫn khỏe'), findsOneWidget);
      // Focused screen: no tab bar, no SOS, no second call to action.
      expect(find.byType(AppTabBar), findsNothing);
      expect(find.text('Cần giúp'), findsNothing);
      await tapText(t, 'Tôi vẫn khỏe');
      expect(h.path, '/checkin/oc-demo');
      expect(find.text('Đã xác nhận'), findsOneWidget);
      expect(find.textContaining('lúc'), findsOneWidget);
    });
  }

  testWidgets('F01 not due yet cannot be confirmed', (t) async {
    final h = await openApp(
      t,
      session: const Session(role: UserRole.member, mode: AppThemeMode.senior),
      route: '/checkin/oc-early',
    );
    expect(find.text('Chưa đến giờ'), findsOneWidget);
    expect(find.text('Mở lúc 13:00'), findsOneWidget);
    await t.tap(find.text('Chưa đến giờ'), warnIfMissed: false);
    await settle(t);
    expect(find.text('Đã xác nhận'), findsNothing);
    expect(h.path, '/checkin/oc-early');
  });

  testWidgets('F01 expired and already-confirmed show the real state', (
    t,
  ) async {
    await openApp(t, route: '/checkin/oc-old');
    expect(find.text('Không còn cần nữa'), findsOneWidget);
    await openApp(t, route: '/checkin/oc-done');
    expect(find.text('Đã xác nhận'), findsOneWidget);
    expect(find.textContaining('12:05'), findsOneWidget);
  });
}

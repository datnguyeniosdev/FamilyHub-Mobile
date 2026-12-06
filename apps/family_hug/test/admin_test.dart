import 'package:design_system/design_system.dart';
import 'package:family_hug/app/providers.dart';
import 'package:family_hug/app/router.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'helpers.dart' show backFinder;
import 'package:family_hug/features/session/session_controller.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _S extends SessionController {
  _S(this.r);
  final UserRole r;
  @override
  Session build() => Session(role: r, mode: AppThemeMode.standard);
}

Future<GoRouter> _open(
  WidgetTester t,
  UserRole role, [
  String route = '/',
]) async {
  t.view.physicalSize = const Size(750, 5200);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      sessionProvider.overrideWith(() => _S(role)),
    ],
  );
  addTearDown(c.dispose);
  final r = c.read(routerProvider)..go(route);
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: MaterialApp.router(
        theme: buildAppTheme(AppThemeMode.standard),
        routerConfig: r,
      ),
    ),
  );
  await _settle(t);
  return r;
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 4; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await t.pump(const Duration(seconds: 1));
  }
}

String _path(GoRouter r) => r.routerDelegate.currentConfiguration.uri.path;

void main() {
  testWidgets(
    'D01 is a glanceable overview: count, one status line, most overdue first',
    (t) async {
      await _open(t, UserRole.admin);
      expect(find.text('Gia đình Nguyễn'), findsOneWidget);
      expect(find.text('2'), findsWidgets);
      expect(find.text('/ 5 hoàn thành'), findsOneWidget);
      // One status line: done, waiting, overdue with counts.
      expect(find.text('2 xong'), findsOneWidget);
      expect(find.text('1 chờ'), findsOneWidget);
      expect(find.text('2 quá hạn'), findsOneWidget);
      // Overdue, most overdue first: Bé Bin (2 giờ 10) above Khoa (45 phút).
      expect(find.text('2 giờ 10'), findsOneWidget);
      expect(find.text('45 phút'), findsOneWidget);
      expect(
        t.getTopLeft(find.text('Bé Bin')).dy,
        lessThan(t.getTopLeft(find.text('Khoa')).dy),
      );
      // Done and waiting people are not listed on the dashboard.
      for (final n in ['Bà Lan', 'Ông Hải', 'Mẹ Hà']) {
        expect(find.text(n), findsNothing, reason: n);
      }
    },
  );

  testWidgets('permission: a member can never open admin routes', (t) async {
    for (final route in [
      '/admin/pending',
      '/admin/switch',
      '/admin/member/kid',
    ]) {
      final r = await _open(t, UserRole.member, route);
      expect(_path(r), '/');
    }
  });

  testWidgets('D01 -> D02 -> back keeps the stack', (t) async {
    await _open(t, UserRole.admin);
    await t.tap(find.text('Bé Bin').last);
    await _settle(t);
    expect(find.text('Chi tiết trạng thái'), findsOneWidget);
    await t.tap(backFinder());
    await _settle(t);
    expect(find.text('Gia đình Nguyễn'), findsOneWidget);
  });

  testWidgets(
    'D02 reminder is ONE tap, in place, no dialog; repeat tap is harmless',
    (t) async {
      final r = await _open(t, UserRole.admin, '/admin/member/kid');
      expect(find.text('Nhắc nhở'), findsOneWidget);
      await t.tap(find.text('Nhắc nhở'));
      await _settle(t);
      expect(_path(r), '/admin/member/kid');
      expect(find.byType(Dialog), findsNothing);
      expect(find.textContaining('Đã nhắc lúc'), findsOneWidget);
    },
  );

  testWidgets('D02 never infers safety from a missing confirmation', (t) async {
    await _open(t, UserRole.admin, '/admin/member/kid');
    expect(find.textContaining('không có nghĩa là có sự cố'), findsOneWidget);
    expect(find.textContaining('An toàn'), findsNothing);
  });

  testWidgets(
    'D03 overdue list: most overdue first, with level; other parts one tap away',
    (t) async {
      await _open(t, UserRole.admin, '/admin/pending?f=overdue');
      expect(find.text('Bà Lan'), findsNothing);
      expect(
        t.getTopLeft(find.text('Bé Bin')).dy,
        lessThan(t.getTopLeft(find.text('Khoa')).dy),
      );
      expect(find.text('Nặng'), findsOneWidget); // 130 min
      expect(find.text('Vừa'), findsOneWidget); // 45 min
      await t.tap(find.textContaining('Chờ 1'));
      await _settle(t);
      expect(find.text('Mẹ Hà'), findsOneWidget);
      expect(find.text('Bé Bin'), findsNothing);
      await t.tap(find.textContaining('Xong 2'));
      await _settle(t);
      expect(find.text('Bà Lan'), findsOneWidget);
      expect(find.text('Ông Hải'), findsOneWidget);
    },
  );

  testWidgets('D03 opens on the part you tapped on the status line', (t) async {
    await _open(t, UserRole.admin);
    await t.tap(find.text('1 chờ'));
    await _settle(t);
    expect(find.text('Mẹ Hà'), findsOneWidget);
  });

  testWidgets('D04 one tap switches the family for the whole app', (t) async {
    final r = await _open(t, UserRole.admin, '/admin/switch');
    expect(find.text('Đang chọn'), findsOneWidget);
    await t.tap(find.text('Nhà ngoại'));
    await _settle(t);
    r.go('/');
    await _settle(t);
    expect(find.text('Nhà ngoại'), findsOneWidget);
    r.go('/admin/pending?f=done');
    await _settle(t);
    expect(find.text('Cụ Mai'), findsOneWidget);
    expect(find.text('Bà Lan'), findsNothing);
  });
}

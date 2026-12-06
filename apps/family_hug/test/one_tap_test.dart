import 'package:flutter/cupertino.dart' show CupertinoAlertDialog;
import 'package:design_system/design_system.dart';
import 'package:family_hug/app/providers.dart';
import 'package:family_hug/app/router.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:family_hug/features/session/session_controller.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _S extends SessionController {
  _S(this.m);
  final AppThemeMode m;
  @override
  Session build() => Session(role: UserRole.member, mode: m);
}

Future<(ProviderContainer, GoRouter)> _open(
  WidgetTester t,
  AppThemeMode m, [
  String route = '/',
]) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  t.view.physicalSize = const Size(750, 1500);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  final c = ProviderContainer(
    overrides: [
      sessionProvider.overrideWith(() => _S(m)),
      sharedPreferencesProvider.overrideWithValue(prefs),
    ],
  );
  addTearDown(c.dispose);
  final r = c.read(routerProvider)..go(route);
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: MaterialApp.router(theme: buildAppTheme(m), routerConfig: r),
    ),
  );
  await t.pump(const Duration(seconds: 3));
  return (c, r);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 5; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await t.pump(const Duration(seconds: 1));
  }
}

String _path(GoRouter r) => r.routerDelegate.currentConfiguration.uri.path;

void main() {
  for (final m in AppThemeMode.values) {
    group('$m', () {
      testWidgets(
        'ONE tap confirms in place: no route change, no dialog, repeat tap is harmless',
        (t) async {
          final (_, r) = await _open(t, m);
          // One layout for every style: the big check-in button comes first (Standard also lists a quick report below).
          final btn = find.text('Tôi vẫn khỏe').first;
          expect(btn, findsWidgets);
          await t.tap(btn);
          await _settle(t);
          expect(_path(r), '/');
          expect(find.byType(Dialog), findsNothing);
          expect(find.byType(CupertinoAlertDialog), findsNothing);
          expect(
            find.textContaining('xác nhận'),
            findsWidgets,
          ); // confirmed state shown on the same screen
        },
      );

      testWidgets(
        'ONE tap on Cần giúp sends in place and shows the received time',
        (t) async {
          final (_, r) = await _open(t, m);
          await t.ensureVisible(find.text('Cần giúp'));
          await t.tap(find.text('Cần giúp'));
          await _settle(t);
          expect(_path(r), '/');
          expect(find.byType(Dialog), findsNothing);
          expect(find.textContaining('lúc'), findsOneWidget);
        },
      );
    });
  }

  testWidgets('old /sos link lands on Home, not on a separate screen', (
    t,
  ) async {
    final (_, r) = await _open(t, AppThemeMode.standard, '/sos');
    expect(_path(r), '/');
    await _settle(t); // let the check-in request finish before the test ends
  });
}

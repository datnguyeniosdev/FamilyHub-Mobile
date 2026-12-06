import 'package:design_system/design_system.dart';
import 'package:family_hug/app/providers.dart';
import 'package:family_hug/app/router.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:family_hug/features/session/session_controller.dart';
import 'package:flutter/cupertino.dart' show CupertinoAlertDialog;
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SeededSession extends SessionController {
  SeededSession(this.seed);
  final Session seed;
  @override
  Session build() => seed;
}

class Harness {
  Harness(this.c, this.router);
  final ProviderContainer c;
  final GoRouter router;
  Session get session => c.read(sessionProvider);

  /// Top of the stack, including routes opened with push.
  String get path {
    final cfg = router.routerDelegate.currentConfiguration;
    final last = cfg.last;
    return last is ImperativeRouteMatch ? last.matches.uri.path : cfg.uri.path;
  }
}

/// Opens the real app (router + theme) with a seeded session and in-memory prefs.
Future<Harness> openApp(
  WidgetTester t, {
  Session session = const Session(
    role: UserRole.admin,
    mode: AppThemeMode.standard,
  ),
  String route = '/',
  double textScale = 1,
  Size size = const Size(750, 2600),
  Map<String, Object> prefsValues = const {},
  int rounds = 4,
  bool dark = false,
  List<Override> overrides = const [],
}) async {
  SharedPreferences.setMockInitialValues(prefsValues);
  final prefs = await SharedPreferences.getInstance();
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      sessionProvider.overrideWith(() => SeededSession(session)),
      ...overrides,
    ],
  );
  addTearDown(c.dispose);
  final router = c.read(routerProvider)..go(route);
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: Consumer(
        builder: (_, ref, _) => MaterialApp.router(
          theme: buildAppTheme(
            ref.watch(sessionProvider).mode,
            brightness: dark ? Brightness.dark : Brightness.light,
          ),
          routerConfig: router,
          builder: (ctx, child) => MediaQuery(
            data: MediaQuery.of(
              ctx,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
      ),
    ),
  );
  await settle(t, rounds: rounds);
  return Harness(c, router);
}

/// Lets fake timers, real async work and animations finish.
Future<void> settle(WidgetTester t, {int rounds = 4}) async {
  for (var i = 0; i < rounds; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await t.pump(const Duration(seconds: 1));
  }
}

Future<void> tapText(WidgetTester t, String text, {bool first = false}) async {
  final f = find.text(text);
  await t.ensureVisible(first ? f.first : f);
  await t.tap(first ? f.first : f);
  await settle(t);
}

Future<void> typeInto(WidgetTester t, String label, String value) async {
  // Fields have a visible label above them; the TextField is the next sibling in the column.
  final field = find
      .ancestor(of: find.text(label), matching: find.byType(Column))
      .first;
  await t.enterText(
    find.descendant(of: field, matching: find.byType(TextField)).first,
    value,
  );
  await t.pump();
}

/// Taps an AppButton by its label (titles and buttons often share the same words).
Future<void> tapButton(WidgetTester t, String label) async {
  final f = find
      .descendant(of: find.byType(AppButton), matching: find.text(label))
      .first;
  await t.ensureVisible(f);
  await t.tap(f);
  await settle(t);
}

/// Taps a button inside the open dialog (dialog titles and page rows often share the same words).
Future<void> tapDialog(WidgetTester t, String label) async {
  await t.tap(
    find.descendant(
      of: find.byType(CupertinoAlertDialog),
      matching: find.text(label),
    ),
  );
  await settle(t);
}

/// Taps the screen's Back / Cancel / Close navigation button (the semantic one, not a Material BackButton).
Finder backFinder() => find.byWidgetPredicate(
  (w) =>
      w is BackButton || // screens not yet moved to the semantic components
      w is AppNavigationButton &&
          (w.role == NavigationButtonRole.back ||
              w.role == NavigationButtonRole.cancel ||
              w.role == NavigationButtonRole.close),
);

Future<void> goBack(WidgetTester t) async {
  // Navigation buttons ignore repeat taps for 400 ms of real time; wait it out between two back taps.
  await t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 450)),
  );
  await t.tap(backFinder().first);
}

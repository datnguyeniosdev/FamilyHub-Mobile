import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:family_hug/app/providers.dart';
import 'package:family_hug/app/router.dart';
import 'package:family_hug/features/pairing/pairing.dart';
import 'package:family_hug/features/pairing/pairing_providers.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:family_hug/features/session/session_controller.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Clock implements Clock {
  DateTime t = DateTime(2026, 12, 5, 9);
  @override
  DateTime now() => t;
}

PairCode _issue(PairingRepository r, [String id = 'm1']) => r.issue(
  memberId: id,
  name: 'Bà Lan',
  role: UserRole.member,
  mode: AppThemeMode.senior,
);

void main() {
  test('parsePairCode accepts our link or 6 digits and nothing else', () {
    expect(parsePairCode('familyhug://pair/482913'), '482913');
    expect(parsePairCode(' 482913 '), '482913');
    expect(parsePairCode('https://evil.example/482913'), isNull);
    expect(parsePairCode('familyhug://pair/48291'), isNull);
    expect(parsePairCode('familyhug://pair/4829133'), isNull);
    expect(parsePairCode('hello'), isNull);
  });

  group('PairingRepository', () {
    test('a code works once, then is refused as used', () {
      final r = PairingRepository(_Clock());
      final c = _issue(r);
      expect(r.claim(c.code, 'phoneA').isOk, isTrue);
      final again = r.claim(c.code, 'phoneB');
      expect(again, isA<Err<PairCode>>());
      expect((again as Err).failure, isA<ValidationFailure>());
    });

    test('expires after 5 minutes', () {
      final clock = _Clock();
      final r = PairingRepository(clock);
      final c = _issue(r);
      clock.t = clock.t.add(const Duration(minutes: 5, seconds: 1));
      expect((r.peek(c.code) as Err).failure, isA<ExpiredFailure>());
    });

    test('unknown code is not found; a new code replaces the old one', () {
      final r = PairingRepository(_Clock());
      expect((r.peek('000000') as Err).failure, isA<NotFoundFailure>());
      final first = _issue(r);
      final second = _issue(r);
      expect(r.peek(first.code).isOk, first.code == second.code);
      expect(r.peek(second.code).isOk, isTrue);
    });

    test('one device per account: a new sign-in signs the old device out', () {
      final r = PairingRepository(_Clock());
      r.claim(_issue(r).code, 'phoneA');
      expect(r.isActive('m1', 'phoneA'), isTrue);
      r.claim(_issue(r).code, 'phoneB');
      expect(r.isActive('m1', 'phoneA'), isFalse);
      expect(r.isActive('m1', 'phoneB'), isTrue);
    });

    test('admin revoke signs the person out everywhere', () {
      final r = PairingRepository(_Clock());
      r.claim(_issue(r).code, 'phoneA');
      r.revoke('m1');
      expect(r.isActive('m1', 'phoneA'), isFalse);
      expect(r.hasDevice('m1'), isFalse);
    });
  });

  testWidgets('member signs in with a code in one tap and gets role and style', (
    t,
  ) async {
    t.view.physicalSize = const Size(750, 1600);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(c.dispose);
    final code = _issue(c.read(pairingRepositoryProvider)).code;
    final router = c.read(routerProvider)..go('/auth/code');
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp.router(
          theme: buildAppTheme(AppThemeMode.standard),
          routerConfig: router,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '123456');
    await t.pump();
    expect(find.textContaining('Không tìm thấy mã'), findsOneWidget);
    await t.enterText(find.byType(TextField), code);
    await t.pump();
    await t.tap(find.text('Đăng nhập là Bà Lan'));
    await t.pump(const Duration(seconds: 10));
    final s = c.read(sessionProvider);
    expect(s.signedIn, isTrue);
    expect(s.displayName, 'Bà Lan');
    expect(s.mode, AppThemeMode.senior);
    expect(s.role, UserRole.member);
    // Another device signs in as the same person: this one must be signed out.
    c
        .read(pairingRepositoryProvider)
        .claim(_issue(c.read(pairingRepositoryProvider)).code, 'other');
    expect(
      c
          .read(pairingRepositoryProvider)
          .isActive('m1', c.read(deviceIdProvider)),
      isFalse,
    );
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets(
    'scan button opens the camera; a valid QR fills the code, others are refused',
    (t) async {
      t.view.physicalSize = const Size(750, 1600);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      void Function(String)? feed;
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          qrCameraBuilderProvider.overrideWithValue((onRaw, onError) {
            feed = onRaw;
            return const ColoredBox(color: Colors.black);
          }),
        ],
      );
      addTearDown(c.dispose);
      final code = _issue(c.read(pairingRepositoryProvider)).code;
      final router = c.read(routerProvider)..go('/auth/code');
      await t.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp.router(
            theme: buildAppTheme(AppThemeMode.standard),
            routerConfig: router,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(
        find.text('Quét mã QR'),
        findsNothing,
        reason: 'scan is an icon in the field, not a button',
      );
      await t.tap(find.byTooltip('Quét mã QR'));
      await t.pumpAndSettle();
      feed!('https://evil.example/x');
      await t.pump();
      expect(find.textContaining('không phải mã đăng nhập'), findsOneWidget);
      expect(
        find.byType(IconButton),
        findsOneWidget,
        reason: 'close is the only control',
      );
      feed!('familyhug://pair/$code');
      await t.pumpAndSettle();
      expect(find.text('Đăng nhập là Bà Lan'), findsOneWidget);
      expect(
        c.read(sessionProvider).signedIn,
        isFalse,
        reason: 'scan alone must not sign in',
      );
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 10));
    },
  );
}

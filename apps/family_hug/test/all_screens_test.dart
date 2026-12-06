import 'package:design_system/design_system.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Every screen of the signed-in app. Matrix: role x style x text size on a small 375x667 phone.
const _appRoutes = [
  '/',
  '/schedules',
  '/inbox',
  '/inbox/overdue',
  '/inbox/e5',
  '/sos/incoming/e1',
  '/history',
  '/history/member/kid',
  '/history/event/e3',
  '/profile',
  '/profile/edit',
  '/settings/accessibility',
  '/settings/notifications',
  '/settings/contacts',
  '/settings/privacy',
  '/settings/mode',
  '/emergency',
  '/settings/transfer',
  '/checkin/oc-demo',
  '/checkin/oc-early',
  '/checkin/oc-old',
  '/checkin/oc-done',
  '/admin/pending',
  '/admin/member/kid',
  '/admin/switch',
  '/admin/members',
  '/admin/members/kid',
  '/admin/members/kid/role',
  '/admin/members/kid/mode',
  '/admin/members/add',
  '/admin/invite',
  '/schedules/s1',
  '/schedules/new',
  '/schedules/s1/edit',
];

/// Signed-out and "no family yet" flows.
const _outRoutes = [
  '/onboarding/1',
  '/onboarding/2',
  '/onboarding/3',
  '/auth/welcome',
  '/auth/register',
  '/auth/login',
  '/auth/reset',
];
const _setupRoutes = [
  '/family/setup/start',
  '/family/setup/create',
  '/family/setup/join',
  '/family/setup/profile',
];

void main() {
  const small = Size(750, 1334);
  // One family-side role with full rights, one read-only, one member: the UI differs only by these.
  for (final role in [UserRole.admin, UserRole.viewer, UserRole.member]) {
    for (final mode in AppThemeMode.values) {
      for (final scale in [1.0, 2.0]) {
        for (final route in _appRoutes) {
          testWidgets('$route $role $mode x$scale', (t) async {
            await openApp(
              t,
              session: Session(role: role, mode: mode),
              route: route,
              textScale: scale,
              size: small,
            );
            expect(t.takeException(), isNull);
          });
        }
      }
    }
  }

  for (final mode in AppThemeMode.values) {
    for (final scale in [1.0, 2.0]) {
      for (final route in _outRoutes) {
        testWidgets('$route signed-out $mode x$scale', (t) async {
          await openApp(
            t,
            session: Session(
              role: UserRole.member,
              mode: mode,
              signedIn: false,
              hasFamily: false,
            ),
            route: route,
            textScale: scale,
            size: small,
          );
          expect(t.takeException(), isNull);
        });
      }
      for (final route in _setupRoutes) {
        testWidgets('$route no-family $mode x$scale', (t) async {
          await openApp(
            t,
            session: Session(
              role: UserRole.member,
              mode: mode,
              hasFamily: false,
            ),
            route: route,
            textScale: scale,
            size: small,
          );
          expect(t.takeException(), isNull);
        });
      }
      testWidgets('/splash $mode x$scale', (t) async {
        await openApp(
          t,
          session: Session(
            role: UserRole.member,
            mode: mode,
            signedIn: false,
            hasFamily: false,
          ),
          route: '/splash',
          textScale: scale,
          size: small,
          rounds: 0,
        );
        expect(t.takeException(), isNull);
        await settle(t, rounds: 3);
      });
    }
  }

  // Dark theme: every screen must still build without layout errors.
  for (final role in [UserRole.admin, UserRole.member]) {
    for (final mode in AppThemeMode.values) {
      for (final route in _appRoutes) {
        testWidgets('dark $route $role $mode', (t) async {
          await openApp(
            t,
            session: Session(role: role, mode: mode),
            route: route,
            size: small,
            dark: true,
          );
          expect(t.takeException(), isNull);
        });
      }
    }
  }
}

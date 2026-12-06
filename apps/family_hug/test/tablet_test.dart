import 'package:family_hug/shared/app_tab_bar.dart';
import 'package:design_system/design_system.dart' hide Text;
import 'package:family_hug/features/session/domain/session.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Logical sizes (dp/pt): iPad mini portrait, iPad Pro 11 portrait/landscape, Android tablet, foldable open.
const _sizes = {
  'iPad mini portrait': Size(744, 1133),
  'iPad 11 portrait': Size(834, 1194),
  'iPad 11 landscape': Size(1194, 834),
  'iPad 13 landscape': Size(1376, 1032),
  'Android tablet 10in': Size(800, 1280),
  'Android foldable open': Size(673, 841),
};

const _routes = [
  '/',
  '/schedules',
  '/schedules/s1',
  '/admin/members',
  '/admin/members/kid',
  '/history',
  '/profile',
  '/inbox',
  '/checkin/oc-demo',
  '/schedules/new',
  '/settings/accessibility',
];

Size _physical(Size logical) => logical * 2;

void main() {
  for (final e in _sizes.entries) {
    for (final role in [UserRole.admin, UserRole.member]) {
      for (final mode in AppThemeMode.values) {
        for (final route in _routes) {
          testWidgets('${e.key} $role $mode $route', (t) async {
            await openApp(
              t,
              session: Session(role: role, mode: mode),
              route: route,
              size: _physical(e.value),
            );
            expect(t.takeException(), isNull);
          });
        }
      }
    }
  }

  testWidgets('Standard on a tablet: rail, no bottom bar', (t) async {
    await openApp(t, size: _physical(_sizes['iPad 11 portrait']!));
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(AppTabBar), findsNothing);
  });

  testWidgets('Standard on a phone: bottom bar, no rail', (t) async {
    await openApp(t, size: const Size(750, 1334));
    expect(find.byType(AppTabBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
  });

  testWidgets('Senior and Kids on a tablet: no bars, content column limited', (
    t,
  ) async {
    for (final mode in [AppThemeMode.senior, AppThemeMode.kids]) {
      await openApp(
        t,
        session: Session(role: UserRole.member, mode: mode),
        size: _physical(_sizes['iPad 11 portrait']!),
      );
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byType(AppTabBar), findsNothing);
      expect(
        t.getSize(find.byType(CheckInButton)).width,
        lessThanOrEqualTo(560),
      );
    }
  });

  testWidgets('tablet landscape: routine list and detail side by side', (
    t,
  ) async {
    final h = await openApp(
      t,
      route: '/schedules',
      size: _physical(_sizes['iPad 13 landscape']!),
    );
    expect(find.text('Chọn một lịch'), findsOneWidget);
    await tapText(t, '07:30 · Con đã đến trường chưa?');
    expect(h.path, '/schedules'); // no new screen: the right pane changed
    expect(find.text('Chi tiết lịch'), findsOneWidget);
    expect(find.text('Người nhận'), findsOneWidget);
  });

  testWidgets('tablet landscape: member list and member detail side by side', (
    t,
  ) async {
    final h = await openApp(
      t,
      route: '/admin/members',
      size: _physical(_sizes['iPad 13 landscape']!),
    );
    expect(find.text('Chọn một thành viên'), findsOneWidget);
    await tapText(t, 'Bé Bin');
    expect(h.path, '/admin/members');
    expect(find.text('Chi tiết thành viên'), findsOneWidget);
  });

  testWidgets('phone: tapping a routine still opens its own screen', (t) async {
    final h = await openApp(
      t,
      route: '/schedules',
      size: const Size(750, 1334),
    );
    await tapText(t, '07:30 · Con đã đến trường chưa?');
    expect(h.path, '/schedules/s2');
  });

  testWidgets(
    'tablet landscape / desktop: overview left, the person detail right (no new screen)',
    (t) async {
      final h = await openApp(t, size: _physical(_sizes['iPad 13 landscape']!));
      expect(find.text('Chọn một người'), findsOneWidget);
      expect(find.byType(StatusBar), findsOneWidget);
      await tapText(t, 'Bé Bin');
      expect(h.path, '/');
      expect(find.text('Gọi Bé Bin'), findsOneWidget);
      expect(find.text('Quá hạn 2 giờ 10 · Nặng'), findsOneWidget);
    },
  );

  testWidgets('phone: tapping the most overdue person opens its own screen', (
    t,
  ) async {
    final h = await openApp(t, size: const Size(750, 1334));
    await tapText(t, 'Bé Bin');
    expect(h.path, '/admin/member/kid');
  });
}

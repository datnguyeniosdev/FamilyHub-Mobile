import 'package:design_system/design_system.dart' hide Text;
import 'package:family_hug/features/session/domain/session.dart';
import 'package:flutter/material.dart' as m;
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// One minimal Home for every style (spec F05): the check-in button, Call and Help must all be on screen
/// without scrolling on a normal phone, in every style.
void main() {
  for (final mode in AppThemeMode.values) {
    for (final h in [667.0, 750.0, 874.0]) {
      testWidgets('Check-in, Call and Help on screen: $mode ${h.toInt()}pt', (
        t,
      ) async {
        await openApp(
          t,
          size: m.Size(750, h * 2),
          session: Session(role: UserRole.member, mode: mode),
        );
        expect(
          t.getRect(find.byType(CheckInButton)).bottom,
          lessThan(h),
          reason: 'check-in button visible',
        );
        expect(
          t.getRect(find.text('Cần giúp')).bottom,
          lessThan(h - 16),
          reason: 'Help visible',
        );
        expect(
          t.getRect(find.text('Gọi')).bottom,
          lessThan(h - 16),
          reason: 'Call visible',
        );
      });
    }
  }

  testWidgets(
    'Home is minimal: greeting, question, button, Call and Help only',
    (t) async {
      for (final mode in AppThemeMode.values) {
        await openApp(
          t,
          session: Session(role: UserRole.member, mode: mode),
        );
        expect(
          find.byType(m.FloatingActionButton),
          findsNothing,
          reason: '$mode',
        );
        expect(find.byType(CheckInButton), findsOneWidget, reason: '$mode');
        final call = t.getRect(find.text('Gọi'));
        final help = t.getRect(find.text('Cần giúp'));
        expect(
          (call.center.dy - help.center.dy).abs(),
          lessThan(24),
          reason: 'Call and Help share a row ($mode)',
        );
        expect(call.overlaps(help), isFalse, reason: '$mode');
        expect(
          find.byType(AppCard),
          findsNothing,
          reason: 'no cards on Home ($mode)',
        );
      }
    },
  );
}

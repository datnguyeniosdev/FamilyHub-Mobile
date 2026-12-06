import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:design_system/design_system.dart' hide Text;
import 'package:family_hug/features/session/domain/session.dart';
import 'package:family_hug/shared/adaptive.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

DisplayFeature _hinge(
  Rect r, [
  DisplayFeatureState s = DisplayFeatureState.postureFlat,
]) => DisplayFeature(bounds: r, type: DisplayFeatureType.hinge, state: s);

void main() {
  testWidgets('Duo spanned: panes split exactly at the vertical hinge', (
    t,
  ) async {
    // 2228x1440 physical (dpr 2) = 1114x720 dp; hinge 540..574 dp.
    const hinge = Rect.fromLTWH(540, 0, 34, 720);
    await openApp(
      t,
      session: const Session(role: UserRole.admin, mode: AppThemeMode.standard),
      route: '/admin/members',
      size: const Size(2228, 1440),
    );
    t.view.displayFeatures = [_hinge(hinge)];
    await t.pumpAndSettle();
    final split = find.byType(SplitView);
    expect(split, findsOneWidget);
    // Nothing of the master pane crosses into the hinge band.
    final masterRight = t
        .getTopRight(
          find.descendant(of: split, matching: find.byType(SizedBox)).first,
        )
        .dx;
    expect(masterRight, lessThanOrEqualTo(hinge.left + 0.5));
    expect(t.takeException(), isNull);
  });

  testWidgets('Tabletop: check-in button sits below the horizontal fold', (
    t,
  ) async {
    const fold = Rect.fromLTWH(0, 400, 750, 20);
    await openApp(
      t,
      session: const Session(
        role: UserRole.member,
        mode: AppThemeMode.standard,
      ),
      size: const Size(1500, 1600),
    );
    t.view.displayFeatures = [
      _hinge(fold, DisplayFeatureState.postureHalfOpened),
    ];
    await t.pumpAndSettle();
    expect(
      t.getTopLeft(find.byType(CheckInButton)).dy,
      greaterThanOrEqualTo(fold.bottom),
    );
    expect(t.takeException(), isNull);
  });
}

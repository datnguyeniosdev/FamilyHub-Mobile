import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';

Widget _app(CheckInButtonState s, {VoidCallback? onTap}) => MaterialApp(
  theme: buildAppTheme(AppThemeMode.standard),
  home: Scaffold(
    body: Center(
      child: CheckInButton(
        state: s,
        label: 'Tôi vẫn khỏe',
        sublabel: 'Chạm một lần',
        haptics: false,
        onPressed: onTap ?? () {},
      ),
    ),
  ),
);

void main() {
  testWidgets('same size in every state (no layout shift)', (t) async {
    final sizes = <Size>{};
    for (final s in CheckInButtonState.values) {
      await t.pumpWidget(_app(s));
      sizes.add(t.getSize(find.byType(HeroCheckInButton)));
    }
    expect(sizes.length, 1);
  });

  testWidgets('press sinks the face and the base stays; release restores', (
    t,
  ) async {
    var taps = 0;
    await t.pumpWidget(_app(CheckInButtonState.pending, onTap: () => taps++));
    final face = find.byType(AnimatedPositioned).last;
    final base = find.byType(AnimatedPositioned).first;
    double top(Finder f) => t.widget<AnimatedPositioned>(f).top!;
    final f0 = top(face);
    final b0 = top(base);
    final g = await t.startGesture(t.getCenter(find.byType(HeroCheckInButton)));
    await t.pump();
    expect(top(face), f0 + 5);
    expect(top(base), b0);
    await g.up();
    await t.pumpAndSettle();
    expect(top(face), f0);
    expect(taps, 1);
  });

  testWidgets('not tappable while sending or after confirmed', (t) async {
    var taps = 0;
    for (final s in [
      CheckInButtonState.submitting,
      CheckInButtonState.confirmed,
    ]) {
      await t.pumpWidget(_app(s, onTap: () => taps++));
      await t.tap(find.byType(HeroCheckInButton));
      await t.pump(const Duration(milliseconds: 300));
    }
    expect(taps, 0);
  });
}

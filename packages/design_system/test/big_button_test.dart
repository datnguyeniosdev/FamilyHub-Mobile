import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget c) => MaterialApp(
  theme: buildAppTheme(AppThemeMode.senior),
  home: Scaffold(body: Center(child: c)),
);

void main() {
  testWidgets(
    'CheckInButton taps only when pending, keeps its size across states',
    (t) async {
      var taps = 0;
      await t.pumpWidget(
        _wrap(
          CheckInButton(
            state: CheckInButtonState.pending,
            label: 'Tôi vẫn khỏe',
            onPressed: () => taps++,
          ),
        ),
      );
      final size = t.getSize(find.byType(BigRoundButton));
      await t.tap(find.byType(BigRoundButton));
      expect(taps, 1);
      await t.pumpWidget(
        _wrap(
          CheckInButton(
            state: CheckInButtonState.confirmed,
            label: 'Đã xác nhận',
            onPressed: () => taps++,
          ),
        ),
      );
      expect(t.getSize(find.byType(BigRoundButton)), size);
      await t.tap(find.byType(BigRoundButton));
      expect(taps, 1);
    },
  );

  testWidgets('Senior theme has bigger touch targets than standard', (t) async {
    expect(
      AppTokens.senior.buttonHeight,
      greaterThan(AppTokens.standard.buttonHeight),
    );
    expect(AppTokens.senior.buttonHeight, greaterThanOrEqualTo(64));
  });
}

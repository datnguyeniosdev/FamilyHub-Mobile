import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

double _lum(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double contrast(Color a, Color b) {
  final x = _lum(a), y = _lum(b);
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

void main() {
  // Spec section 8: WCAG AA 4.5:1 for normal text.
  for (final (name, base) in [
    ('standard', AppTokens.standard),
    ('senior', AppTokens.senior),
    ('kids', AppTokens.kids),
  ]) {
    for (final t in [base, base.asDark()]) {
      final tag = '$name ${t.dark ? 'dark' : 'light'}';
      test('contrast AA: $tag', () {
        for (final (label, fg, bg) in [
          ('text/bg', t.text, t.bg),
          ('text/surface', t.text, t.surface),
          ('secondary/bg', t.textSecondary, t.bg),
          ('secondary/surface', t.textSecondary, t.surface),
          ('accent/bg', t.accent, t.bg),
          ('danger/bg', t.danger, t.bg),
          ('danger/surface', t.danger, t.surface),
        ]) {
          expect(contrast(fg, bg), greaterThanOrEqualTo(4.5), reason: label);
        }
      });
    }
  }
}

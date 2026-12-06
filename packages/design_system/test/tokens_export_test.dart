import 'dart:convert';
import 'dart:io';

import 'package:design_system/design_system.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

String _hex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

Map<String, Object> _tokens(AppTokens t) => {
  'color': {
    'background': _hex(t.bg),
    'surface': _hex(t.surface),
    'sage': _hex(t.sage),
    'ink': _hex(t.text),
    'secondary': _hex(t.textSecondary),
    'border': _hex(t.border),
    'accent': _hex(t.accent),
    'danger': _hex(t.danger),
  },
  'size': {
    'display': t.h1,
    'title': t.h2,
    'body': t.subFont,
    'supporting': t.labelFont,
    'buttonFont': t.buttonFont,
    'primaryHeight': t.buttonHeight,
    'rowHeight': t.rowHeight,
    'actionBarHeight': t.actionBarHeight,
    'chipHeight': t.chipHeight,
    'checkInDiameter': t.checkIn,
    'cardRadius': t.cardRadius,
    'buttonRadius': t.buttonRadius,
  },
};

/// Developer handoff: docs/design-tokens.json is generated from the code, never typed by hand.
/// Run `UPDATE_TOKENS=1 flutter test packages/design_system/test/tokens_export_test.dart` after changing a token.
void main() {
  test('docs/design-tokens.json matches the tokens in code', () {
    final doc = {
      r'$description':
          'Family Hug design tokens, generated from packages/design_system. Units: pt (iOS), dp/sp (Android).',
      'brand': {
        'primary': _hex(AppColors.primary),
        'success': _hex(AppColors.success),
        'warning': _hex(AppColors.warning),
        'emergency': _hex(AppColors.emergency),
        'onPrimary': '#FFFFFF',
      },
      'spacing': [4, 8, 12, 16, 20, 24, 32, 40, 48],
      'motion': {
        'pressScale': 0.96,
        'pressMs': [120, 180],
      },
      'modes': {
        for (final (name, t) in [
          ('standard', AppTokens.standard),
          ('senior', AppTokens.senior),
          ('kids', AppTokens.kids),
        ])
          name: {'light': _tokens(t), 'dark': _tokens(t.asDark())},
      },
    };
    final text = '${const JsonEncoder.withIndent('  ').convert(doc)}\n';
    final file = File('../../docs/design-tokens.json');
    if (Platform.environment['UPDATE_TOKENS'] == '1' || !file.existsSync()) {
      file.writeAsStringSync(text);
    }
    expect(file.readAsStringSync(), text);
  });
}

import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import '../tokens/app_colors.dart';

/// Navigation sizes and colours. Project design tokens, not Apple's exact measurements.
/// Senior style gets bigger targets and text; Standard and Kids share the base values.
@immutable
class NavTokens {
  const NavTokens._({
    required this.minHeight,
    required this.preferredHeight,
    required this.horizontalPadding,
    required this.actionSpacing,
    required this.visualDiameter,
    required this.minTouchTarget,
    required this.iconSize,
    required this.actionTextSize,
  });

  static const standard = NavTokens._(
    minHeight: 44,
    preferredHeight: 48,
    horizontalPadding: 16,
    actionSpacing: 8,
    visualDiameter: 40,
    minTouchTarget: 48,
    iconSize: 22,
    actionTextSize: 17,
  );
  static const senior = NavTokens._(
    minHeight: 64,
    preferredHeight: 72,
    horizontalPadding: 16,
    actionSpacing: 12,
    visualDiameter: 56,
    minTouchTarget: 64,
    iconSize: 28,
    actionTextSize: 22,
  );

  /// Picks the set for the current style (Senior buttons are 76 high in [AppTokens]).
  static NavTokens of(BuildContext context) {
    final t = Theme.of(context).extension<AppTokens>();
    return t != null && t.buttonHeight >= 76 ? senior : standard;
  }

  final double minHeight;
  final double preferredHeight;
  final double horizontalPadding;
  final double actionSpacing;
  final double visualDiameter;
  final double minTouchTarget;
  final double iconSize;
  final double actionTextSize;

  static const double largeTitleSize = 34;
  static const double inlineTitleSize = 17;
  static const double groupedRadius = 24;

  // Colours that never change with style.
  static const prominentBackground = AppColors.primary;
  static const prominentForeground = AppColors.white;
  static const tintedBackground = Color(0xFFE1EAE0);
  static const tintedForeground = AppColors.primary;
}

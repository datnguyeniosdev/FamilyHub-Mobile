import 'package:flutter/material.dart';

import '../tokens/app_colors.dart';

/// Semantic, theme-dependent sizes and colours. One instance per [AppThemeMode].
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.bg,
    required this.surface,
    required this.text,
    required this.textSecondary,
    required this.border,
    required this.buttonHeight,
    required this.buttonFont,
    required this.buttonRadius,
    required this.subFont,
    required this.labelFont,
    required this.chipHeight,
    required this.rowHeight,
    required this.cardRadius,
    required this.h1,
    required this.h2,
    required this.actionBarHeight,
    this.checkIn = 220,
    this.sage = const Color(0xFFDCECE0),
    this.accent = AppColors.primary,
    this.danger = AppColors.emergencyDeep,
    this.dark = false,
  });

  final Color bg;
  final Color surface;
  final Color text;
  final Color textSecondary;
  final Color border;
  final double buttonHeight;
  final double buttonFont;
  final double buttonRadius;
  final double subFont;
  final double labelFont;
  final double chipHeight;
  final double rowHeight;
  final double cardRadius;
  final double h1;
  final double h2;
  final double actionBarHeight;

  /// Check-in button diameter: 220 standard, 240-280 accessible (spec V3.1 section 3).
  final double checkIn;

  /// Soft surface (sage) for selected rows and small highlights.
  final Color sage;

  /// Brand colour for text and icons on the page background (lighter in dark mode for contrast).
  final Color accent;

  /// Error and destructive text colour on the page background.
  final Color danger;
  final bool dark;

  /// Same sizes, dark palette. Senior stays higher contrast than the others (spec: accessible by default).
  AppTokens asDark() {
    final strong = buttonHeight >= 72;
    return AppTokens(
      bg: strong ? const Color(0xFF0A1512) : const Color(0xFF101C19),
      surface: strong ? const Color(0xFF14211D) : const Color(0xFF1A2924),
      text: strong ? const Color(0xFFFFFFFF) : const Color(0xFFF1F6F2),
      textSecondary: strong ? const Color(0xFFD0DED7) : const Color(0xFFB5C9BE),
      border: strong ? const Color(0xFF6A8478) : const Color(0xFF40584D),
      buttonHeight: buttonHeight,
      buttonFont: buttonFont,
      buttonRadius: buttonRadius,
      subFont: subFont,
      labelFont: labelFont,
      chipHeight: chipHeight,
      rowHeight: rowHeight,
      cardRadius: cardRadius,
      h1: h1,
      h2: h2,
      actionBarHeight: actionBarHeight,
      checkIn: checkIn,
      sage: const Color(0xFF294138),
      accent: const Color(0xFF91D5C5),
      danger: const Color(0xFFFFB4AB),
      dark: true,
    );
  }

  static const standard = AppTokens(
    bg: Color(0xFFF0F3EB),
    surface: Color(0xFFF8F8F6),
    text: Color(0xFF202B28),
    textSecondary: Color(0xFF52665D),
    border: Color(0xFFDCE5DF),
    buttonHeight: 60,
    buttonFont: 18,
    buttonRadius: 28,
    subFont: 17,
    labelFont: 15,
    chipHeight: 30,
    rowHeight: 64,
    cardRadius: 20,
    h1: 32,
    h2: 24,
    actionBarHeight: 72,
    checkIn: 264,
  );

  static const senior = AppTokens(
    bg: Color(0xFFFAFCF8),
    surface: Color(0xFFFFFFFF),
    text: Color(0xFF1A1612),
    textSecondary: Color(0xFF37463F),
    border: Color(0xFFA9BAAE),
    buttonHeight: 76,
    buttonFont: 22,
    buttonRadius: 32,
    subFont: 22,
    labelFont: 18,
    chipHeight: 36,
    rowHeight: 88,
    cardRadius: 20,
    h1: 40,
    h2: 30,
    actionBarHeight: 88,
    checkIn: 288,
  );

  static const kids = AppTokens(
    bg: Color(0xFFFFF7E6),
    surface: Color(0xFFFFFDF9),
    text: Color(0xFF2F2A24),
    textSecondary: Color(0xFF574F40),
    border: Color(0xFFEBD9B4),
    buttonHeight: 64,
    buttonFont: 20,
    buttonRadius: 32,
    subFont: 19,
    labelFont: 16,
    chipHeight: 34,
    rowHeight: 72,
    cardRadius: 24,
    h1: 34,
    h2: 26,
    actionBarHeight: 80,
    checkIn: 264,
  );

  /// Senior keeps a visible edge so shadows are never the only cue that something is a control.
  Border? get edge => h1 > 36 ? Border.all(color: border, width: 1.5) : null;

  /// Pressed / selected surface: looks pushed in (darker upper-left, lighter lower-right).
  Gradient get inset => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: dark
        ? [const Color(0xFF0F1A16), surface]
        : [const Color(0xFFD9E3D6), const Color(0xFFEEF3EA)],
  );

  /// Soft raised look: a white highlight top-left and a tinted shadow bottom-right (light from the upper left).
  /// [depth] 1 = base/card, 0.5 = small control.
  List<BoxShadow> soft([double depth = 1]) => dark
      ? [
          BoxShadow(
            color: const Color(0x66000000),
            offset: Offset(4 * depth, 6 * depth),
            blurRadius: 14 * depth,
          ),
          BoxShadow(
            color: const Color(0x0AFFFFFF),
            offset: Offset(-3 * depth, -3 * depth),
            blurRadius: 10 * depth,
          ),
        ]
      : [
          BoxShadow(
            color: const Color(0xFFFFFFFF),
            offset: Offset(-5 * depth, -5 * depth),
            blurRadius: 12 * depth,
          ),
          BoxShadow(
            color: const Color(0x2A5F7A66),
            offset: Offset(5 * depth, 7 * depth),
            blurRadius: 16 * depth,
          ),
        ];

  @override
  AppTokens copyWith() => this;

  @override
  AppTokens lerp(ThemeExtension<AppTokens>? other, double t) =>
      t < 0.5 ? this : (other as AppTokens? ?? this);
}

extension AppTokensX on BuildContext {
  AppTokens get tokens => Theme.of(this).extension<AppTokens>()!;
}

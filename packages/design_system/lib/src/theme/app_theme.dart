import 'package:flutter/material.dart';

import '../tokens/app_colors.dart';
import 'app_theme_mode.dart';
import 'app_tokens.dart';

/// Builds the full ThemeData for a style and brightness. Dark palettes live in [AppTokens.asDark].
ThemeData buildAppTheme(
  AppThemeMode mode, {
  Brightness brightness = Brightness.light,
}) {
  final base = switch (mode) {
    AppThemeMode.standard => AppTokens.standard,
    AppThemeMode.senior => AppTokens.senior,
    AppThemeMode.kids => AppTokens.kids,
  };
  final dark = brightness == Brightness.dark;
  final t = dark ? base.asDark() : base;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: dark ? t.accent : AppColors.primary,
    onPrimary: dark ? const Color(0xFF00201D) : AppColors.white,
    secondary: AppColors.success,
    onSecondary: AppColors.white,
    error: AppColors.emergency,
    onError: AppColors.white,
    surface: t.surface,
    onSurface: t.text,
    outline: t.border,
  );
  final text = TextTheme(
    headlineLarge: TextStyle(
      fontSize: t.h1,
      fontWeight: FontWeight.w700,
      height: 1.25,
      color: t.text,
    ),
    headlineMedium: TextStyle(
      fontSize: t.h2,
      fontWeight: FontWeight.w700,
      height: 1.25,
      color: t.text,
    ),
    bodyLarge: TextStyle(
      fontSize: t.subFont,
      fontWeight: FontWeight.w500,
      height: 1.4,
      color: t.textSecondary,
    ),
    bodyMedium: TextStyle(
      fontSize: t.labelFont + 1,
      fontWeight: FontWeight.w500,
      height: 1.35,
      color: t.textSecondary,
    ),
    labelLarge: TextStyle(
      fontSize: t.buttonFont,
      fontWeight: FontWeight.w600,
      color: t.text,
    ),
    labelMedium: TextStyle(
      fontSize: t.labelFont,
      fontWeight: FontWeight.w600,
      color: t.textSecondary,
    ),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: t.bg,
    textTheme: text,
    extensions: [t],
    splashFactory: InkSparkle.splashFactory,
    // Chips: hairline border and soft sage when selected, never the default heavy outline.
    chipTheme: ChipThemeData(
      backgroundColor: t.surface,
      selectedColor: t.sage,
      checkmarkColor: t.accent,
      side: BorderSide(color: t.border),
      labelStyle: TextStyle(
        color: t.text,
        fontSize: t.labelFont + 2,
        fontWeight: FontWeight.w500,
      ),
      secondaryLabelStyle: TextStyle(color: t.text),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: t.bg,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: t.text,
    ),
  );
}

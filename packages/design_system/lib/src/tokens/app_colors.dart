import 'package:flutter/painting.dart';

/// Raw palette from the spec (section 02). Components read semantic tokens, not these directly.
abstract final class AppColors {
  static const primary = Color(0xFF005B55);
  static const primaryDeep = Color(0xFF00423D);
  static const primaryLight = Color(0xFF23958D);
  static const success = Color(0xFF28764F);
  static const successDeep = Color(0xFF1B5638);
  static const successLight = Color(0xFF53B07F);
  static const successTint = Color(0xFFDCEBDD);
  static const emergency = Color(0xFFC92D2D);
  static const emergencyDeep = Color(0xFF9B1F1F);
  static const emergencyLight = Color(0xFFF0615B);
  static const emergencyTint = Color(0xFFF8D9D6);
  static const warning = Color(0xFFF6C85F);
  static const warningTint = Color(0xFFFBEBBE);
  static const warningInk = Color(0xFF6B4E00);
  static const info = Color(0xFFD1E8F8);
  static const infoInk = Color(0xFF1D5A85);
  static const peachTint = Color(0xFFFADBCB);
  static const peachInk = Color(0xFF8F4325);
  static const mutedTint = Color(0xFFE7ECE8);
  static const white = Color(0xFFFFFFFF);
}

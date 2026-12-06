import 'package:flutter/material.dart';

import '../icons/app_icon.dart';
import '../theme/app_tokens.dart';
import '../tokens/app_colors.dart';
import 'hero_check_in_button.dart';

/// Visual states of the one-tap check-in button (spec section 03).
enum CheckInButtonState {
  pending,
  submitting,
  confirmed,
  failed,
  queued,
  alreadyConfirmed,
  expired,

  /// Asked too early: not tappable until the window opens (spec F06 "Not due yet").
  notDue,
}

class CheckInButton extends StatelessWidget {
  const CheckInButton({
    required this.state,
    required this.label,
    required this.onPressed,
    this.sublabel,
    this.diameter = 264,
    this.haptics = true,
    this.icon = AppIcon.heart,
    super.key,
  });

  final CheckInButtonState state;
  final String label;
  final String? sublabel;
  final VoidCallback onPressed;
  final double diameter;
  final bool haptics;

  /// The routine's own glyph, shown while the button can be tapped (pending).
  final AppIcon icon;

  @override
  Widget build(BuildContext context) {
    final dark = context.tokens.dark;
    final teal = dark ? const Color(0xFF91D5C5) : AppColors.primary;
    final tealFg = dark ? const Color(0xFF102D28) : Colors.white;
    final green = dark ? const Color(0xFF8CD5A7) : AppColors.success;
    final greenFg = dark ? const Color(0xFF0B2E1B) : Colors.white;
    final (colors, _, stateIcon, fg) = switch (state) {
      CheckInButtonState.pending ||
      CheckInButtonState.submitting => ([teal, teal, teal], teal, icon, tealFg),
      CheckInButtonState.failed => (
        [teal, teal, teal],
        teal,
        AppIcon.repeat,
        tealFg,
      ),
      CheckInButtonState.confirmed || CheckInButtonState.alreadyConfirmed => (
        [green, green, green],
        green,
        AppIcon.check,
        greenFg,
      ),
      // Warning surface always takes dark text (spec section 3).
      CheckInButtonState.queued => (
        const [AppColors.warning, AppColors.warning, AppColors.warning],
        AppColors.warning,
        AppIcon.wifiOff,
        const Color(0xFF3D2E00),
      ),
      CheckInButtonState.expired || CheckInButtonState.notDue => (
        dark
            ? const [Color(0xFF2B3D36), Color(0xFF2B3D36), Color(0xFF2B3D36)]
            : const [Color(0xFFDDE5DF), Color(0xFFDDE5DF), Color(0xFFDDE5DF)],
        const Color(0xFF788C80),
        state == CheckInButtonState.notDue ? AppIcon.clock : AppIcon.timerOff,
        dark ? const Color(0xFFD0DED7) : const Color(0xFF3F4F47),
      ),
    };
    final tappable =
        state == CheckInButtonState.pending ||
        state == CheckInButtonState.failed;
    return HeroCheckInButton(
      face: colors[1],
      haptics: haptics,
      icon: stateIcon,
      label: label,
      sublabel: sublabel,
      busy: state == CheckInButtonState.submitting,
      enabled: tappable,
      foreground: fg,
      diameter: diameter,
      semanticLabel: sublabel == null ? label : '$label. $sublabel',
      onPressed: tappable ? onPressed : null,
    );
  }
}

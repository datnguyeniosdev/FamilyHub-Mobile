import 'package:flutter/material.dart';

import '../icons/app_icon.dart';
import '../theme/app_tokens.dart';
import '../tokens/app_colors.dart';
import 'big_round_button.dart';

/// SOS is ONE tap: no confirm dialog. Sending locks the button against repeat taps.
enum EmergencyButtonState { ready, sending, sent, failed }

class EmergencyButton extends StatelessWidget {
  const EmergencyButton({
    required this.state,
    required this.label,
    required this.onPressed,
    this.sublabel,
    this.diameter = 220,
    super.key,
  });

  final EmergencyButtonState state;
  final String label;
  final String? sublabel;
  final VoidCallback onPressed;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    final sent = state == EmergencyButtonState.sent;
    final dark = context.tokens.dark;
    // Dark mode has its own foreground/background pair (never white on pale red).
    final bg = sent
        ? (dark ? const Color(0xFF8CD5A7) : AppColors.success)
        : (dark ? const Color(0xFFFFB4AB) : AppColors.emergency);
    final fg = dark ? const Color(0xFF4A0B08) : Colors.white;
    final colors = [bg, bg, bg];
    final tappable =
        state == EmergencyButtonState.ready ||
        state == EmergencyButtonState.failed;
    return BigRoundButton(
      gradient: colors,
      halo: bg,
      icon: switch (state) {
        EmergencyButtonState.sent => AppIcon.check,
        EmergencyButtonState.failed => AppIcon.repeat,
        _ => AppIcon.sos,
      },
      label: label,
      sublabel: sublabel,
      busy: state == EmergencyButtonState.sending,
      enabled: tappable,
      diameter: diameter,
      foreground: sent && dark ? const Color(0xFF0B2E1B) : fg,
      semanticLabel: sublabel == null ? label : '$label. $sublabel',
      onPressed: tappable ? onPressed : null,
    );
  }
}

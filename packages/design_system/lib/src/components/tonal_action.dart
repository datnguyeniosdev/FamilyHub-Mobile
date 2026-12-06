import 'package:flutter/material.dart' hide Text;
import '../l10n/translate.dart';
import 'app_text.dart';

import '../icons/app_icon.dart';
import '../theme/app_tokens.dart';

enum ActionTone { call, sos }

({List<Color> bg, Color ink, List<Color> tile}) _style(ActionTone tone) =>
    switch (tone) {
      ActionTone.call => (
        bg: const [Color(0xFFE4F0E4), Color(0xFFD3E7D6)],
        ink: const Color(0xFF0F4A2C),
        tile: const [Color(0xFF4BA073), Color(0xFF28764F)],
      ),
      ActionTone.sos => (
        bg: const [Color(0xFFFBE3E0), Color(0xFFF5CBC6)],
        ink: const Color(0xFF8E1B1B),
        tile: const [Color(0xFFE45B55), Color(0xFFC92D2D)],
      ),
    };

class _Tile extends StatelessWidget {
  const _Tile(this.icon, this.colors, this.size);
  final AppIcon icon;
  final List<Color> colors;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ),
      borderRadius: BorderRadius.circular(size * 0.34),
      boxShadow: const [
        BoxShadow(
          color: Color(0x59003C32),
          blurRadius: 9,
          offset: Offset(0, 5),
          spreadRadius: -4,
        ),
      ],
    ),
    child: Center(
      child: AppIconView(icon, size: size * 0.5, color: Colors.white),
    ),
  );
}

BoxDecoration _deco(List<Color> bg, double r) =>
    BoxDecoration(color: bg.first, borderRadius: BorderRadius.circular(r));

/// Style A (Senior): wide tonal bar, 3D icon tile, big label. Touch target >= 80.
class TonalActionBar extends StatelessWidget {
  const TonalActionBar({
    required this.label,
    required this.icon,
    required this.tone,
    required this.onPressed,
    this.sublabel,
    super.key,
  });
  final String label;
  final String? sublabel;
  final AppIcon icon;
  final ActionTone tone;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final s = _style(tone);
    final t = context.tokens;
    return Semantics(
      button: true,
      label: translate(sublabel == null ? label : '$label. $sublabel'),
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: onPressed,
        child: Ink(
          padding: const EdgeInsets.only(left: 14, right: 18),
          decoration: _deco(s.bg, 28),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: t.actionBarHeight),
            child: Row(
              children: [
                _Tile(icon, s.tile, 52),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          color: s.ink,
                          fontWeight: FontWeight.w700,
                          fontSize: t.buttonFont + 1,
                        ),
                      ),
                      if (sublabel != null)
                        Text(
                          sublabel!,
                          style: TextStyle(
                            color: s.ink,
                            fontWeight: FontWeight.w700,
                            fontSize: t.labelFont,
                          ),
                        ),
                    ],
                  ),
                ),
                AppIconView(
                  AppIcon.chevronRight,
                  size: 22,
                  color: s.ink.withValues(alpha: 0.6),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Style D (Kids): vertical pastel card with a large icon tile.
class TonalActionCard extends StatelessWidget {
  const TonalActionCard({
    required this.label,
    required this.icon,
    required this.tone,
    required this.onPressed,
    this.sublabel,
    super.key,
  });
  final String label;
  final String? sublabel;
  final AppIcon icon;
  final ActionTone tone;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final s = _style(tone);
    return Semantics(
      button: true,
      label: translate(sublabel == null ? label : '$label. $sublabel'),
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: onPressed,
        child: Ink(
          padding: const EdgeInsets.all(12),
          decoration: _deco(s.bg, 28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 116),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _Tile(icon, s.tile, 60),
                const SizedBox(height: 10),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: s.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 20,
                  ),
                ),
                if (sublabel != null)
                  Text(
                    sublabel!,
                    style: TextStyle(
                      color: s.ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

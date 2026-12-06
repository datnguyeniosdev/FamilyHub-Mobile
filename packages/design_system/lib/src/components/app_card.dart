import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Card: information level, a barely raised surface.
class AppCard extends StatelessWidget {
  const AppCard({
    required this.child,
    this.tint,
    this.padding = const EdgeInsets.all(16),
    super.key,
  });
  final Widget child;
  final List<Color>? tint;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    // Minimal card: no border, no shadow. The surface is almost the page colour, so spacing does the grouping.
    // A tint only whispers (35% towards the tint): colour is for meaning, not decoration.
    final fill = tint == null
        ? t.surface
        : Color.alphaBlend(
            tint!.first.withValues(alpha: t.dark ? 0.2 : 0.35),
            t.surface,
          );
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(t.cardRadius),
        // Information card: very low depth.
        boxShadow: t.soft(0.35),
        border: t.edge,
      ),
      child: child,
    );
  }
}

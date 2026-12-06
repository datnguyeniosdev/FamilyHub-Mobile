import 'package:flutter/material.dart';

import '../icons/app_icon.dart';
import '../theme/app_tokens.dart';

enum IconTileStyle { plain, raised, recessed, solid }

enum IconTileSize {
  small(40, 20, 14),
  standard(48, 24, 16),
  large(64, 32, 20),
  senior(72, 36, 24);

  const IconTileSize(this.box, this.glyph, this.radius);
  final double box;
  final double glyph;
  final double radius;
}

/// A glyph inside a container. The glyph SVG never carries a shadow or background: the container draws them.
/// plain = no container, raised = pickers and quick actions, recessed = selected/pressed, solid = primary or critical.
class IconTile extends StatelessWidget {
  const IconTile(
    this.icon, {
    this.style = IconTileStyle.raised,
    this.size = IconTileSize.standard,
    this.color,
    this.background,
    super.key,
  });
  final AppIcon icon;
  final IconTileStyle style;
  final IconTileSize size;

  /// Glyph colour. Defaults to the accent (inverse white for solid).
  final Color? color;

  /// Container colour. Defaults per style.
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final fg =
        color ?? (style == IconTileStyle.solid ? Colors.white : t.accent);
    final glyph = AppIconView(icon, size: size.glyph, color: fg);
    if (style == IconTileStyle.plain) {
      return SizedBox(
        width: size.box,
        height: size.box,
        child: Center(child: glyph),
      );
    }
    final r = BorderRadius.circular(size.radius);
    final decoration = switch (style) {
      IconTileStyle.raised => BoxDecoration(
        color: background ?? t.surface,
        borderRadius: r,
        boxShadow: t.soft(0.4),
        border: t.edge,
      ),
      IconTileStyle.recessed => BoxDecoration(
        gradient: background == null ? t.inset : null,
        color: background,
        borderRadius: r,
        border: t.edge,
      ),
      _ => BoxDecoration(color: background ?? t.accent, borderRadius: r),
    };
    return Container(
      width: size.box,
      height: size.box,
      decoration: decoration,
      child: Center(child: glyph),
    );
  }
}

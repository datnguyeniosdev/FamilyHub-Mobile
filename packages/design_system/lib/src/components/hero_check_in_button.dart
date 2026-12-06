import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';

import '../icons/app_icon.dart';
import '../l10n/translate.dart';
import '../theme/app_tokens.dart';
import 'app_text.dart';

/// The one hero control of Member Home and Focused Check-in: a physical, tactile button.
///
/// Five layers, lit from the upper left, shadows to the lower right:
/// 1. soft raised base, 2. recessed inner ring, 3. physical depth (the button's side),
/// 4. matte coloured face, 5. white icon and text.
/// Size and position never change between states; only face colour, icon and text do.
/// Pressing moves the face down ~5 pt and shrinks the depth and the outer shadow; the base stays put.
class HeroCheckInButton extends StatefulWidget {
  const HeroCheckInButton({
    required this.face,
    required this.foreground,
    required this.label,
    required this.semanticLabel,
    this.icon,
    this.sublabel,
    this.busy = false,
    this.enabled = true,
    this.haptics = true,
    this.onPressed,
    this.diameter = 264,
    super.key,
  });

  /// Face colour of the current state (teal when pending, green when confirmed...).
  final Color face;
  final Color foreground;
  final AppIcon? icon;
  final String label;
  final String? sublabel;
  final String semanticLabel;
  final bool busy;
  final bool enabled;

  /// The user's haptics setting (Settings > Accessibility).
  final bool haptics;
  final VoidCallback? onPressed;

  /// Outer base diameter: 264 standard, 288 senior (shrinks on small screens).
  final double diameter;

  @override
  State<HeroCheckInButton> createState() => _HeroCheckInButtonState();
}

class _HeroCheckInButtonState extends State<HeroCheckInButton> {
  bool _down = false;

  bool get _active =>
      widget.enabled && !widget.busy && widget.onPressed != null;

  /// Moves [c] lighter/darker in HSL.
  static Color _shift(Color c, double d) {
    final h = HSLColor.fromColor(c);
    return h.withLightness((h.lightness + d).clamp(0.0, 1.0)).toColor();
  }

  static double _contrast(Color a, Color b) {
    final l1 = a.computeLuminance();
    final l2 = b.computeLuminance();
    return (l1 > l2 ? l1 + 0.05 : l2 + 0.05) /
        (l1 > l2 ? l2 + 0.05 : l1 + 0.05);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final wide = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final o = widget.diameter;
    // Big text: the round base becomes a rounded rectangle so words are never cut.
    final w = wide ? o * 1.25 : o;
    final h = wide ? o * 0.9 : o;
    final ringInset = o * 0.0455; // 264 -> 12
    final faceInset = o * 0.0757; // 264 -> 20 (face 224)
    final depth = o * 0.0265; // 264 -> 7
    final press = _down ? 5.0 : 0.0;
    final fg = widget.foreground;
    // Highlight edge of the face: lighter, but never so light that the text drops under 4.5:1.
    var hi = 0.09;
    var highlight = _shift(widget.face, hi);
    while (hi > 0.01 && _contrast(highlight, fg) < 4.5) {
      hi -= 0.02;
      highlight = _shift(widget.face, hi);
    }
    final side = _shift(widget.face, -0.06);
    final baseColor = t.dark ? t.surface : const Color(0xFFF8F8F6);
    final ringColor = t.dark
        ? _shift(t.surface, -0.03)
        : const Color(0xFFDCE7D9);
    final dur = reduce ? Duration.zero : const Duration(milliseconds: 110);
    final back = reduce ? Duration.zero : const Duration(milliseconds: 180);

    BorderRadius rad(double inset) => BorderRadius.circular(
      wide ? (48 - inset).clamp(8.0, 60.0) : (h - 2 * inset) / 2,
    );
    Widget layer(
      double inset, {
      required Decoration decoration,
      double dy = 0,
      Duration? d,
      Widget? child,
    }) => AnimatedPositioned(
      duration: d ?? dur,
      curve: Curves.easeOut,
      left: inset,
      top: inset + dy,
      width: w - 2 * inset,
      height: h - 2 * inset,
      child: DecoratedBox(decoration: decoration, child: child),
    );

    final labelStyle = TextStyle(
      color: fg,
      fontWeight: FontWeight.w700,
      fontSize: o * 0.121,
      height: 1.1,
    );
    final content = DefaultTextStyle(
      style: labelStyle,
      textAlign: TextAlign.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (widget.busy)
            SizedBox(
              width: o * 0.18,
              height: o * 0.18,
              child: reduce
                  ? Icon(Icons.more_horiz, color: fg, size: o * 0.18)
                  : CircularProgressIndicator(
                      strokeWidth: 5,
                      color: fg,
                      backgroundColor: fg.withValues(alpha: 0.3),
                    ),
            )
          else if (widget.icon != null)
            AppIconView(widget.icon!, size: o * 0.182, color: fg),
          const SizedBox(height: 6),
          Flexible(
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(widget.label)),
          ),
          if (widget.sublabel != null) ...[
            const SizedBox(height: 4),
            Text(
              widget.sublabel!,
              style: TextStyle(
                color: fg,
                fontSize: o * 0.0606,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );

    return Semantics(
      button: true,
      enabled: _active,
      label: translate(widget.semanticLabel),
      liveRegion: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _active ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: _active
            ? () {
                if (widget.haptics) HapticFeedback.lightImpact();
                widget.onPressed!();
              }
            : null,
        child: SizedBox(
          width: w,
          height: h,
          child: Stack(
            children: [
              // 1. Soft raised base (never moves).
              layer(
                0,
                decoration: BoxDecoration(
                  color: baseColor,
                  borderRadius: rad(0),
                  boxShadow: t.soft(1),
                ),
              ),
              // 2. Recessed inner ring: darker upper-left edge, lighter lower-right, like a dish.
              layer(
                ringInset,
                decoration: BoxDecoration(
                  borderRadius: rad(ringInset),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      _shift(ringColor, -0.05),
                      ringColor,
                      _shift(ringColor, 0.04),
                    ],
                  ),
                ),
              ),
              // 3. Physical depth: the button's side, fixed; its outer shadow shrinks on press.
              layer(
                faceInset,
                dy: depth,
                decoration: BoxDecoration(
                  color: side,
                  borderRadius: rad(faceInset),
                  boxShadow: [
                    BoxShadow(
                      color: side.withValues(alpha: 0.30),
                      blurRadius: _down ? 5 : 12,
                      offset: Offset(0, _down ? 3 : 8),
                    ),
                  ],
                ),
              ),
              // 4 + 5. Matte face with icon and text; sinks 5 pt while pressed.
              layer(
                faceInset,
                dy: press,
                d: _down ? dur : back,
                decoration: BoxDecoration(
                  borderRadius: rad(faceInset),
                  gradient: RadialGradient(
                    center: const Alignment(-0.45, -0.5),
                    radius: 1.05,
                    colors: [highlight, widget.face],
                    stops: const [0, 0.85],
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: o * 0.09),
                  child: content,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

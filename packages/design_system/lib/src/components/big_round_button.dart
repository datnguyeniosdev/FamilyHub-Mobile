import 'package:flutter/material.dart' hide Text;
import '../l10n/translate.dart';
import 'app_text.dart';

import '../icons/app_icon.dart';

/// The big circle used by one-tap check-in and SOS.
/// Size and position never change between states; only colour, icon and text do.
LinearGradient _soft(Color c) {
  final h = HSLColor.fromColor(c);
  Color shade(double d) =>
      h.withLightness((h.lightness + d).clamp(0.0, 1.0)).toColor();
  return LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [shade(0.05), c, shade(-0.07)],
  );
}

class BigRoundButton extends StatefulWidget {
  const BigRoundButton({
    required this.gradient,
    required this.halo,
    required this.label,
    required this.semanticLabel,
    this.icon,
    this.sublabel,
    this.busy = false,
    this.enabled = true,
    this.onPressed,
    this.foreground = Colors.white,
    this.diameter = 236,
    super.key,
  });

  /// light, mid, deep stops.
  final List<Color> gradient;
  final Color halo;
  final AppIcon? icon;
  final String label;
  final String? sublabel;
  final String semanticLabel;
  final bool busy;
  final bool enabled;
  final VoidCallback? onPressed;
  final Color foreground;
  final double diameter;

  @override
  State<BigRoundButton> createState() => _BigRoundButtonState();
}

class _BigRoundButtonState extends State<BigRoundButton> {
  bool _down = false;

  bool get _active =>
      widget.enabled && !widget.busy && widget.onPressed != null;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final wide = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final d = widget.diameter;
    final g = widget.gradient;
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
        onTap: _active ? widget.onPressed : null,
        child: AnimatedScale(
          scale: _down && !reduce ? 0.96 : 1,
          duration: reduce ? Duration.zero : const Duration(milliseconds: 140),
          child: Container(
            // Big text: the circle becomes a rounded rectangle so words are never cut (spec V3.1 section 4).
            width: wide ? d * 1.25 : d,
            height: wide ? d * 0.85 : d,
            padding: EdgeInsets.symmetric(horizontal: d * 0.11),
            decoration: BoxDecoration(
              shape: wide ? BoxShape.rectangle : BoxShape.circle,
              borderRadius: wide ? BorderRadius.circular(48) : null,
              // One soft gradient from the button's own colour: light top-left, deeper bottom-right.
              // No ring, no thick edge, no hard shadow.
              gradient: _soft(g[1]),
            ),
            child: DefaultTextStyle(
              style: TextStyle(
                color: widget.foreground,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.busy)
                    SizedBox(
                      width: 34,
                      height: 34,
                      // Reduce Motion: show a static ring instead of spinning (spec section 11).
                      child: reduce
                          ? Icon(Icons.more_horiz, color: widget.foreground)
                          : CircularProgressIndicator(
                              strokeWidth: 5,
                              color: widget.foreground,
                              backgroundColor: widget.foreground.withValues(
                                alpha: 0.3,
                              ),
                            ),
                    )
                  else if (widget.icon != null)
                    AppIconView(
                      widget.icon!,
                      size: d * 0.22,
                      color: widget.foreground,
                    ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        widget.label,
                        style: TextStyle(fontSize: d * 0.127),
                      ),
                    ),
                  ),
                  if (widget.sublabel != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      widget.sublabel!,
                      style: TextStyle(
                        fontSize: d * 0.063,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

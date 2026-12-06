import 'package:flutter/material.dart' hide Text;
import '../l10n/translate.dart';
import 'app_text.dart';

import '../icons/app_icon.dart';
import '../theme/app_tokens.dart';
import '../tokens/app_colors.dart';

enum AppButtonVariant { primary, secondary, danger }

class AppButton extends StatefulWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = AppButtonVariant.primary,
    this.loading = false,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final AppIcon? icon;
  final AppButtonVariant variant;
  final bool loading;

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final label = widget.label;
    final onPressed = widget.onPressed;
    final icon = widget.icon;
    final variant = widget.variant;
    final loading = widget.loading;
    final t = context.tokens;
    final enabled = onPressed != null && !loading;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final (fg, fill) = switch (variant) {
      AppButtonVariant.primary =>
        t.dark
            ? (const Color(0xFF102D28), t.accent)
            : (Colors.white, AppColors.primary),
      AppButtonVariant.danger =>
        t.dark
            ? (const Color(0xFF4A0B08), t.danger)
            : (Colors.white, AppColors.emergency),
      AppButtonVariant.secondary => (t.accent, t.surface),
    };
    return Semantics(
      button: true,
      enabled: enabled,
      label: translate(label),
      child: Opacity(
        opacity: onPressed == null ? 0.5 : 1,
        child: Material(
          color: Colors.transparent,
          clipBehavior: Clip.none,
          // Primary: physical (a darker side that sinks when pressed). Secondary: lightly raised neutral.
          child: AnimatedContainer(
            duration: reduce
                ? Duration.zero
                : const Duration(milliseconds: 100),
            transform: Matrix4.translationValues(
              0,
              variant != AppButtonVariant.secondary && _down ? 3 : 0,
              0,
            ),
            height: t.buttonHeight,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(t.buttonRadius),
              border: variant == AppButtonVariant.secondary ? t.edge : null,
              boxShadow: variant == AppButtonVariant.secondary
                  ? (_down ? const [] : t.soft(0.5))
                  : [
                      BoxShadow(
                        color: _shift(fill, -0.07),
                        offset: Offset(0, _down ? 1 : 4),
                      ),
                      BoxShadow(
                        color: _shift(fill, -0.07).withValues(alpha: 0.25),
                        blurRadius: _down ? 3 : 9,
                        offset: Offset(0, _down ? 2 : 7),
                      ),
                    ],
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(t.buttonRadius),
              onHighlightChanged: (v) => setState(() => _down = v),
              onTap: enabled ? onPressed : null,
              child: Center(
                child: loading
                    ? SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: fg,
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (icon != null) ...[
                            AppIconView(icon, size: 22, color: fg),
                            const SizedBox(width: 10),
                          ],
                          Flexible(
                            child: Text(
                              label,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: fg,
                                fontSize: t.buttonFont,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static Color _shift(Color c, double d) {
    final h = HSLColor.fromColor(c);
    return h.withLightness((h.lightness + d).clamp(0.0, 1.0)).toColor();
  }
}

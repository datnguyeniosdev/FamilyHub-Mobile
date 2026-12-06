import 'package:flutter/material.dart';

import '../l10n/translate.dart';
import '../theme/app_tokens.dart';

/// A text action that looks tappable: accent colour, bold, underlined, with a 48 pt touch target.
/// [prefix] is plain supporting text before the link ("Đã có tài khoản?" + link "Đăng nhập").
/// Only the link part is underlined, so people can see exactly what to press.
class AppTextLink extends StatelessWidget {
  const AppTextLink(
    this.label, {
    required this.onPressed,
    this.prefix,
    this.alignment = Alignment.center,
    super.key,
  });
  final String label;
  final String? prefix;
  final VoidCallback? onPressed;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final size = t.buttonFont - 1;
    return Align(
      alignment: alignment,
      widthFactor: 1,
      heightFactor: 1,
      child: Semantics(
        button: true,
        link: true,
        label: translate(prefix == null ? label : '$prefix $label'),
        excludeSemantics: true,
        onTap: onPressed,
        child: TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            tapTargetSize: MaterialTapTargetSize.padded,
            foregroundColor: t.accent,
          ),
          child: Text.rich(
            textAlign: TextAlign.center,
            TextSpan(
              children: [
                if (prefix != null)
                  TextSpan(
                    text: '${translate(prefix!)} ',
                    style: TextStyle(
                      color: t.textSecondary,
                      fontWeight: FontWeight.w500,
                      fontSize: size,
                    ),
                  ),
                TextSpan(
                  text: translate(label),
                  style: TextStyle(
                    color: t.accent,
                    fontWeight: FontWeight.w700,
                    fontSize: size,
                    decoration: TextDecoration.underline,
                    decorationColor: t.accent,
                    decorationThickness: 1.6,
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

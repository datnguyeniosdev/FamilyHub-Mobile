import 'package:flutter/material.dart' hide Text;

import '../icons/app_icon.dart';
import '../l10n/translate.dart';
import '../theme/app_tokens.dart';
import '../tokens/app_colors.dart';
import 'app_text.dart';

enum QuietTone { neutral, call, emergency }

/// Secondary action: tinted fill, thin edge, icon + label (+ one small status line).
/// Two of them sit side by side under the check-in button (Call, Help). Emergency tone colours only the text and icon.
class QuietAction extends StatelessWidget {
  const QuietAction({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.sublabel,
    this.tone = QuietTone.neutral,
    this.compact = false,
    super.key,
  });
  final String label;
  final String? sublabel;
  final AppIcon icon;
  final VoidCallback? onPressed;
  final QuietTone tone;

  /// Compact: no outline, smaller type. For secondary actions that must be reachable but must not compete
  /// with the one main button (Call and Help under the check-in button).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = tone == QuietTone.emergency
        ? (t.dark ? t.danger : AppColors.emergency)
        : tone == QuietTone.call
        ? (t.dark ? const Color(0xFF8CD5A7) : AppColors.success)
        : t.text;
    return Semantics(
      button: true,
      label: translate(sublabel == null ? label : '$label. $sublabel'),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(t.cardRadius),
          // Secondary level: lightly raised neutral surface; only the label and icon carry colour.
          color: t.surface,
          boxShadow: t.soft(0.5),
          border: t.edge,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(t.cardRadius),
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: compact ? 56 : t.actionBarHeight,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AppIconView(icon, size: compact ? 22 : 26, color: color),
                    const SizedBox(width: 10),
                    Flexible(
                      child: compact
                          // One line: "Gọi Hà", "Cần giúp", "Đã báo lúc 09:12". Wraps only when it must.
                          ? Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 5,
                              children: [
                                for (final x in [label, ?sublabel])
                                  Text(
                                    x,
                                    style: TextStyle(
                                      color: color,
                                      fontSize: t.buttonFont - 3,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  label,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  style: TextStyle(
                                    color: color,
                                    fontSize: t.buttonFont,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (sublabel != null)
                                  Text(
                                    sublabel!,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    style: TextStyle(
                                      color: tone == QuietTone.neutral
                                          ? t.textSecondary
                                          : color,
                                      fontSize: t.labelFont,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                              ],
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
}

import 'package:flutter/material.dart' hide Text;
import 'app_text.dart';

import '../icons/app_icon.dart';
import '../theme/app_tokens.dart';
import '../tokens/app_colors.dart';

enum StatusTone { ok, wait, late, sos, info, mute }

/// Status is always text + icon, never colour alone (accessibility).
class StatusChip extends StatelessWidget {
  const StatusChip({
    required this.label,
    required this.tone,
    this.icon,
    super.key,
  });
  final String label;
  final StatusTone tone;
  final AppIcon? icon;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      StatusTone.ok => (AppColors.successTint, const Color(0xFF1C5A39)),
      StatusTone.wait => (AppColors.warningTint, AppColors.warningInk),
      StatusTone.late => (AppColors.peachTint, AppColors.peachInk),
      StatusTone.sos => (AppColors.emergencyTint, const Color(0xFF9B1F1F)),
      StatusTone.info => (AppColors.info, AppColors.infoInk),
      StatusTone.mute => (AppColors.mutedTint, const Color(0xFF52665D)),
    };
    final t = context.tokens;
    return Container(
      constraints: BoxConstraints(minHeight: t.chipHeight),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(t.chipHeight / 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            AppIconView(icon!, size: 14, color: fg),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w600,
                fontSize: t.labelFont,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

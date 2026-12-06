import 'package:flutter/material.dart' hide Text;

import '../icons/app_icon.dart';
import '../l10n/translate.dart';
import '../theme/app_tokens.dart';
import '../tokens/app_colors.dart';
import 'app_text.dart';

/// One line that says it all: a bar split into done / waiting / overdue, with a count and an icon for each part
/// underneath. The bar is never colour alone. Each part is tappable (it opens that list). Counts are check-ins.
class StatusBar extends StatelessWidget {
  const StatusBar({
    required this.done,
    required this.waiting,
    required this.overdue,
    this.onDone,
    this.onWaiting,
    this.onOverdue,
    super.key,
  });
  final int done;
  final int waiting;
  final int overdue;
  final VoidCallback? onDone;
  final VoidCallback? onWaiting;
  final VoidCallback? onOverdue;

  int get total => done + waiting + overdue;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cDone = t.dark ? const Color(0xFF8CD5A7) : AppColors.success;
    final cWait = AppColors.warning;
    final cLate = t.dark ? const Color(0xFFFFB4AB) : AppColors.emergency;
    final label = translate(
      '$done hoàn thành, $waiting chờ, $overdue quá hạn trên tổng $total',
    );
    Widget segment(int n, Color c, VoidCallback? tap) => n == 0
        ? const SizedBox.shrink()
        : Expanded(
            flex: n,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: tap,
              child: Container(
                height: 14,
                margin: const EdgeInsets.symmetric(horizontal: 1),
                decoration: BoxDecoration(
                  color: c,
                  borderRadius: BorderRadius.circular(7),
                ),
              ),
            ),
          );
    Widget part(
      AppIcon icon,
      String text,
      Color c,
      VoidCallback? tap, {
      bool bold = false,
    }) => InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: tap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIconView(icon, size: 16, color: c),
              const SizedBox(width: 4),
              Text(
                text,
                style: TextStyle(
                  color: c,
                  fontSize: t.labelFont,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final ink = t.text;
    return Semantics(
      container: true,
      label: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: total == 0
                ? Container(
                    height: 14,
                    decoration: BoxDecoration(
                      color: t.border,
                      borderRadius: BorderRadius.circular(7),
                    ),
                  )
                : Row(
                    children: [
                      segment(done, cDone, onDone),
                      segment(waiting, cWait, onWaiting),
                      segment(overdue, cLate, onOverdue),
                    ],
                  ),
          ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              part(AppIcon.circleCheck, '$done xong', ink, onDone),
              part(AppIcon.clock, '$waiting chờ', ink, onWaiting),
              part(
                AppIcon.circleAlert,
                '$overdue quá hạn',
                overdue > 0 ? (t.dark ? cLate : const Color(0xFFA32D2D)) : ink,
                onOverdue,
                bold: overdue > 0,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

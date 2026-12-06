import 'package:flutter/cupertino.dart'
    show
        CupertinoAlertDialog,
        CupertinoDialogAction,
        CupertinoSlidingSegmentedControl,
        CupertinoSwitch;
import 'package:flutter/material.dart';

import '../l10n/translate.dart';
import '../theme/app_tokens.dart';
import '../tokens/app_colors.dart';

/// Native-style confirmation (Cupertino alert; Android keeps its own back behaviour). True means "confirm".
/// [destructive] paints the confirm action red. Cancel is always on the left and never the default.
Future<bool> showAppConfirm(
  BuildContext context, {
  required String title,
  String? message,
  required String confirmLabel,
  String cancelLabel = 'Hủy',
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: Text(translate(title)),
      content: message == null ? null : Text(translate(message)),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(translate(cancelLabel)),
        ),
        CupertinoDialogAction(
          isDestructiveAction: destructive,
          isDefaultAction: !destructive,
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(translate(confirmLabel)),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Segmented filter (iOS sliding segmented control). Labels must stay short; long text wraps inside its segment.
class AppSegmentedControl<T extends Object> extends StatelessWidget {
  const AppSegmentedControl({
    required this.segments,
    required this.value,
    required this.onChanged,
    super.key,
  });

  /// In display order.
  final Map<T, String> segments;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>();
    final text = tokens?.text ?? Theme.of(context).colorScheme.onSurface;
    return SizedBox(
      width: double.infinity,
      child: CupertinoSlidingSegmentedControl<T>(
        groupValue: value,
        thumbColor: AppColors.primary,
        backgroundColor: tokens?.surface ?? AppColors.mutedTint,
        onValueChanged: (v) {
          if (v != null) onChanged(v);
        },
        children: {
          for (final e in segments.entries)
            e.key: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              child: Text(
                translate(e.value),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: e.key == value ? AppColors.white : text,
                ),
              ),
            ),
        },
      ),
    );
  }
}

/// On/off switch (iOS look on every platform, Family Hug teal when on).
class AppSwitch extends StatelessWidget {
  const AppSwitch({
    required this.value,
    required this.onChanged,
    this.label,
    super.key,
  });
  final bool value;
  final ValueChanged<bool>? onChanged;

  /// Spoken label; the visible label usually sits in the row beside it.
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
    toggled: value,
    label: label == null ? null : translate(label!),
    child: CupertinoSwitch(
      value: value,
      activeTrackColor: AppColors.primary,
      onChanged: onChanged,
    ),
  );
}

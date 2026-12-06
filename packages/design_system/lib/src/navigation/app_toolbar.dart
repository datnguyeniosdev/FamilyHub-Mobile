import 'package:flutter/cupertino.dart'
    show
        CupertinoActionSheet,
        CupertinoActionSheetAction,
        showCupertinoModalPopup;
import 'package:flutter/material.dart';

import '../l10n/translate.dart';
import 'app_navigation_button.dart';
import 'app_navigation_tokens.dart';

/// One action in a toolbar. Plain data, so the toolbar can decide what stays visible and what goes to the menu.
@immutable
class ToolbarAction {
  const ToolbarAction({
    required this.role,
    required this.onPressed,
    this.label,
    this.badge,
    this.loading = false,
  });
  final NavigationButtonRole role;
  final VoidCallback? onPressed;
  final String? label;
  final int? badge;
  final bool loading;
}

/// Trailing actions of a bar. At most [maxVisible] show; the rest move into a More menu (an action sheet), so touch
/// targets never shrink and nothing overlaps the title. Destructive actions always go to the menu, away from primary ones.
class AppToolbar extends StatelessWidget {
  const AppToolbar({
    required this.actions,
    this.maxVisible = 2,
    this.grouped = false,
    super.key,
  });
  final List<ToolbarAction> actions;
  final int maxVisible;

  /// Draw the visible actions inside one capsule.
  final bool grouped;

  @override
  Widget build(BuildContext context) {
    final nav = NavTokens.of(context);
    final safe = actions
        .where((a) => a.role != NavigationButtonRole.delete)
        .toList();
    final destructive = actions
        .where((a) => a.role == NavigationButtonRole.delete)
        .toList();
    final overflowAll = safe.length > maxVisible || destructive.isNotEmpty;
    final shown = overflowAll && safe.length >= maxVisible
        ? safe.take(maxVisible - 1).toList()
        : safe;
    final hidden = [...safe.skip(shown.length), ...destructive];

    Widget button(ToolbarAction a, [NavigationButtonStyle? style]) =>
        AppNavigationButton(
          role: a.role,
          label: a.label,
          badge: a.badge,
          loading: a.loading,
          onPressed: a.onPressed,
          style: style,
        );

    final children = <Widget>[
      for (final a in shown)
        button(a, grouped ? NavigationButtonStyle.plain : null),
      if (hidden.isNotEmpty)
        AppNavigationButton(
          role: NavigationButtonRole.more,
          style: grouped ? NavigationButtonStyle.plain : null,
          onPressed: () => _showMenu(context, hidden),
        ),
    ];
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: nav.actionSpacing / (grouped ? 2 : 1),
      children: children,
    );
    if (!grouped) return row;
    return Container(
      constraints: BoxConstraints(minHeight: nav.minHeight),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: NavTokens.tintedBackground,
        borderRadius: BorderRadius.circular(NavTokens.groupedRadius),
      ),
      child: row,
    );
  }

  void _showMenu(BuildContext context, List<ToolbarAction> items) {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        actions: [
          for (final a in items)
            CupertinoActionSheetAction(
              isDestructiveAction: a.role == NavigationButtonRole.delete,
              onPressed: () {
                Navigator.of(ctx).pop();
                a.onPressed?.call();
              },
              child: Text(a.label ?? a.role.defaultLabel),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(translate('Hủy')),
        ),
      ),
    );
  }
}

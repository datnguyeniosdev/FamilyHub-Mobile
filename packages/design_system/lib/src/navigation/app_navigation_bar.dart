import 'package:flutter/cupertino.dart'
    show
        CupertinoAlertDialog,
        CupertinoDialogAction,
        CupertinoSliverNavigationBar,
        CupertinoTextThemeData,
        CupertinoTheme,
        CupertinoThemeData;
import 'package:flutter/material.dart';

import '../l10n/translate.dart';
import '../theme/app_tokens.dart';
import '../tokens/app_colors.dart';
import 'app_navigation_button.dart';
import 'app_navigation_tokens.dart';
import 'app_toolbar.dart';

/// Inline title bar for secondary screens: Back on the leading side, title in the middle, actions trailing.
/// Put it above the content; it keeps clear of the status area by itself.
class AppInlineTitleBar extends StatelessWidget {
  const AppInlineTitleBar({
    required this.title,
    this.onBack,
    this.leadingRole = NavigationButtonRole.back,
    this.actions = const [],
    this.trailing,
    super.key,
  });
  final String title;

  /// Back for pushed screens; Close for ones that read as a dismissable page (SOS help).
  final NavigationButtonRole leadingRole;

  /// Null hides Back (root screens).
  final VoidCallback? onBack;
  final List<ToolbarAction> actions;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => _BarFrame(
    leading: onBack == null
        ? null
        : AppNavigationButton(
            role: NavigationButtonRole.back,
            onPressed: onBack,
          ),
    title: Text(
      title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: NavTokens.inlineTitleSize,
        fontWeight: FontWeight.w600,
      ),
    ),
    trailing:
        trailing ?? (actions.isEmpty ? null : AppToolbar(actions: actions)),
  );
}

/// Root screens (tab roots) when the body is not a sliver: big leading title, actions trailing, no Back.
/// Use [AppLargeTitleBar] instead when the body is a CustomScrollView and the title should collapse.
class AppRootTitleBar extends StatelessWidget {
  const AppRootTitleBar({required this.title, this.trailing, super.key});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final nav = NavTokens.of(context);
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          nav.horizontalPadding + 4,
          8,
          nav.horizontalPadding,
          4,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: NavTokens.largeTitleSize,
                  fontWeight: FontWeight.w700,
                  color:
                      Theme.of(context).extension<AppTokens>()?.text ??
                      Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// Sheet header: Close or Cancel on the left, title in the middle, Save or Done on the right.
/// With [dirty] set, closing asks before throwing the edits away.
class AppModalHeader extends StatelessWidget {
  const AppModalHeader({
    required this.title,
    required this.onClose,
    this.useCancelText = false,
    this.onConfirm,
    this.confirmRole = NavigationButtonRole.save,
    this.confirmLoading = false,
    this.dirty = false,
    super.key,
  });
  final String title;
  final VoidCallback onClose;

  /// "Hủy" (Cancel) instead of the X, for edit sheets.
  final bool useCancelText;
  final VoidCallback? onConfirm;
  final NavigationButtonRole confirmRole;
  final bool confirmLoading;
  final bool dirty;

  Future<void> _close(BuildContext context) async {
    if (!dirty || await confirmDiscardChanges(context)) onClose();
  }

  @override
  Widget build(BuildContext context) => _BarFrame(
    leading: AppNavigationButton(
      role: useCancelText
          ? NavigationButtonRole.cancel
          : NavigationButtonRole.close,
      onPressed: () => _close(context),
    ),
    title: Text(
      title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: NavTokens.inlineTitleSize,
        fontWeight: FontWeight.w600,
      ),
    ),
    trailing: onConfirm == null
        ? null
        : AppNavigationButton(
            role: confirmRole,
            loading: confirmLoading,
            onPressed: onConfirm,
          ),
  );
}

/// "Discard changes?" confirmation (native-style alert). True means discard.
Future<bool> confirmDiscardChanges(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: Text(translate('Bỏ thay đổi?')),
      content: Text(translate('Những gì bạn vừa sửa sẽ không được lưu.')),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(translate('Tiếp tục sửa')),
        ),
        CupertinoDialogAction(
          isDestructiveAction: true,
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(translate('Bỏ thay đổi')),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Large title for root screens (Home, Family, Routines, Settings). A sliver: the title collapses into an inline one
/// while scrolling. Uses Flutter's own [CupertinoSliverNavigationBar], tinted with Family Hug colours.
class AppLargeTitleBar extends StatelessWidget {
  const AppLargeTitleBar({
    required this.title,
    this.actions = const [],
    super.key,
  });
  final String title;
  final List<ToolbarAction> actions;

  @override
  Widget build(BuildContext context) {
    final bg =
        Theme.of(context).extension<AppTokens>()?.bg ??
        Theme.of(context).scaffoldBackgroundColor;
    final fg = Theme.of(context).colorScheme.onSurface;
    return CupertinoTheme(
      data: CupertinoThemeData(
        primaryColor: AppColors.primary,
        textTheme: CupertinoTextThemeData(
          navLargeTitleTextStyle: TextStyle(
            fontSize: NavTokens.largeTitleSize,
            fontWeight: FontWeight.w700,
            color: fg,
          ),
          navTitleTextStyle: TextStyle(
            fontSize: NavTokens.inlineTitleSize,
            fontWeight: FontWeight.w600,
            color: fg,
          ),
        ),
      ),
      child: CupertinoSliverNavigationBar(
        largeTitle: Text(title),
        automaticallyImplyLeading: false,
        transitionBetweenRoutes: false, // no Hero: the router owns transitions
        backgroundColor: bg,
        border: null,
        trailing: actions.isEmpty ? null : AppToolbar(actions: actions),
      ),
    );
  }
}

/// Member Home and Focused Check-in: no title, no management actions. Only an optional Back or Close, so the Hero
/// button keeps all the attention.
class AppFocusedHeader extends StatelessWidget {
  const AppFocusedHeader({this.onBack, this.onClose, super.key});
  final VoidCallback? onBack;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => _BarFrame(
    leading: onBack == null
        ? null
        : AppNavigationButton(
            role: NavigationButtonRole.back,
            onPressed: onBack,
          ),
    trailing: onClose == null
        ? null
        : AppNavigationButton(
            role: NavigationButtonRole.close,
            onPressed: onClose,
          ),
  );
}

/// Header of one pane on an unfolded or large screen: its own title and its own actions, nothing across the hinge.
class AppPaneHeader extends StatelessWidget {
  const AppPaneHeader({
    required this.title,
    this.actions = const [],
    super.key,
  });
  final String title;
  final List<ToolbarAction> actions;

  @override
  Widget build(BuildContext context) => _BarFrame(
    // Title leads here: panes read as columns, not as full-width bars.
    title: Align(
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
      ),
    ),
    trailing: actions.isEmpty ? null : AppToolbar(actions: actions),
  );
}

/// Shared layout of the bars: leading, flexible title, trailing. Height follows the content, so large text grows the bar
/// instead of being clipped.
class _BarFrame extends StatelessWidget {
  const _BarFrame({this.leading, this.title, this.trailing});
  final Widget? leading;
  final Widget? title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final nav = NavTokens.of(context);
    return SafeArea(
      bottom: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: nav.preferredHeight),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: nav.horizontalPadding),
          child: Row(
            children: [
              // Same width both sides keeps the title centred when only one side has a button.
              ConstrainedBox(
                constraints: BoxConstraints(minWidth: nav.minTouchTarget),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: leading,
                ),
              ),
              Expanded(child: title ?? const SizedBox.shrink()),
              // Flexible: a wide label at large text shrinks (ellipsis) instead of overflowing the bar.
              Flexible(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: nav.minTouchTarget),
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: trailing,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

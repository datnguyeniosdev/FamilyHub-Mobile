import 'package:flutter/material.dart' hide Text;
import 'package:design_system/design_system.dart';
import 'package:go_router/go_router.dart';

import 'adaptive.dart';

/// Screen frame shared by every screen: header from the semantic navigation components, body, and (on an open Duo) Back
/// in the side strip. Replaces per-screen `Scaffold(appBar: AppBar(...))`.
class ScreenFrame extends StatelessWidget {
  const ScreenFrame({
    required this.title,
    required this.body,
    this.actions,
    this.bottom,
    this.floatingActionButton,
    this.root = false,
    this.showBack = true,
    this.closeInstead = false,
    this.cancelInstead = false,
    this.backFallback = '/',
    super.key,
  });
  final String title;
  final Widget body;
  final List<Widget>? actions;
  final Widget? bottom;
  final Widget? floatingActionButton;

  /// Tab root: large leading title, no Back.
  final bool root;
  final bool showBack;

  /// Dismissable page (SOS help): Close instead of Back.
  final bool closeInstead;

  /// Edit form: Cancel (words) instead of Back. The screen's own PopScope still guards unsaved edits.
  final bool cancelInstead;

  /// Where Back goes when the stack is empty (deep link).
  final String backFallback;

  @override
  Widget build(BuildContext context) {
    final inHeader = showBack && !root;
    // maybePop, not pop: the screen's own PopScope (unsaved edits) must get its say.
    void goBack() => context.canPop()
        ? Navigator.of(context).maybePop()
        : context.go(backFallback);
    final trailing = actions == null || actions!.isEmpty
        // Flexible: a Row hands its children unbounded width, so a long label could never shrink.
        ? null
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [for (final a in actions!) Flexible(child: a)],
          );
    final header = root
        ? AppRootTitleBar(title: title, trailing: trailing)
        : cancelInstead && inHeader
        ? AppModalHeader(title: title, useCancelText: true, onClose: goBack)
        : AppInlineTitleBar(
            title: title,
            onBack: inHeader ? goBack : null,
            leadingRole: closeInstead
                ? NavigationButtonRole.close
                : NavigationButtonRole.back,
            trailing: trailing,
          );
    final content = Column(
      children: [
        header,
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true, // the header already cleared the status area
            child: body,
          ),
        ),
      ],
    );
    return Scaffold(
      floatingActionButton: floatingActionButton,
      body: SafeArea(
        top: false, // the header keeps itself clear of the status area
        child: content,
      ),
      bottomNavigationBar: bottom,
    );
  }
}

/// Standard scrolling page: header, padded list body. Used by every secondary screen.
class PageScaffold extends StatelessWidget {
  const PageScaffold({
    required this.title,
    required this.children,
    this.actions,
    this.bottom,
    this.showBack = true,
    this.closeInstead = false,
    this.cancelInstead = false,
    this.backFallback = '/',
    super.key,
  });
  final String title;
  final List<Widget> children;
  final List<Widget>? actions;
  final Widget? bottom;
  final bool showBack;
  final bool closeInstead;
  final bool cancelInstead;
  final String backFallback;

  @override
  Widget build(BuildContext context) => ScreenFrame(
    title: title,
    actions: actions,
    showBack: showBack,
    closeInstead: closeInstead,
    cancelInstead: cancelInstead,
    backFallback: backFallback,
    bottom: bottom == null
        ? null
        : SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: ContentWidth(shrinkHeight: true, child: bottom!),
            ),
          ),
    body: ContentWidth(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: children,
      ),
    ),
  );
}

/// Vertical gap helper.
class Gap extends StatelessWidget {
  const Gap([this.h = 12]);
  final double h;
  @override
  Widget build(BuildContext context) => SizedBox(height: h);
}

String hm(DateTime? d) => d == null
    ? ''
    : '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
String dmy(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

/// One-line feedback after an action that does not change the screen (copy, undo).
void toast(BuildContext context, String msg, {VoidCallback? undo}) =>
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          action: undo == null
              ? null
              : SnackBarAction(label: translate('Hoàn tác'), onPressed: undo),
        ),
      );

/// Back when there is something to go back to, otherwise [fallback] (deep links open screens with an empty stack).
void popOr(BuildContext context, String fallback) =>
    context.canPop() ? context.pop() : context.go(fallback);

/// Full-height column that still scrolls when text is large: Spacers keep working, nothing overflows.
double _side(double width) => ((width - 560) / 2).clamp(0.0, double.infinity);

class FillScroll extends StatelessWidget {
  const FillScroll({
    required this.child,
    this.padding = const EdgeInsets.all(24),
    super.key,
  });
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => SafeArea(
    // The width this screen really has (a pane or half of a fold), not the window's.
    child: LayoutBuilder(
      builder: (context, box) => CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            // Wide screens: extra side padding keeps the column at most 560 wide without touching its height.
            child: Padding(
              padding: padding.copyWith(
                left: padding.left + _side(box.maxWidth),
                right: padding.right + _side(box.maxWidth),
              ),
              child: child,
            ),
          ),
        ],
      ),
    ),
  );
}

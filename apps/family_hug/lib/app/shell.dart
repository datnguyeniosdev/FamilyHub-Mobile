import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/session/session_controller.dart';
import '../shared/adaptive.dart';
import '../shared/app_tab_bar.dart';
import '../shared/nav_tabs.dart';

/// Bottom tab bar for the Standard style only. Senior and Kids stay bar-free: fewer targets, fewer mistakes.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({required this.child, required this.location, super.key});
  final Widget child;
  final String location;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  Widget get child => widget.child;
  String get location => widget.location;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(sessionProvider);
    // Senior and Kids: no bars, and on a tablet one centred column so the big button stays within reach.
    if (s.mode != AppThemeMode.standard) {
      return ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: ContentWidth(maxWidth: 560, child: child),
      );
    }
    final tabs = tabsFor(s);
    final index = tabs
        .indexWhere((t) => t.path == location)
        .clamp(0, tabs.length - 1);
    final wide = WindowClass.ofContext(context) != WindowClass.compact;
    if (wide) {
      // Tablet: rail on the side (labels when there is room), content beside it. No bottom bar.
      final extended = MediaQuery.sizeOf(context).width >= 1100;
      return Scaffold(
        body: Row(
          children: [
            SafeArea(
              child: NavigationRail(
                selectedIndex: index,
                extended: extended,
                labelType: extended
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.all,
                onDestinationSelected: (i) => context.go(tabs[i].path),
                destinations: [
                  for (final t in tabs)
                    NavigationRailDestination(
                      icon: AppIconView(t.icon, size: 24),
                      label: Text(translate(t.label)),
                    ),
                ],
              ),
            ),
            VerticalDivider(width: 1, color: Theme.of(context).dividerColor),
            Expanded(child: child),
          ],
        ),
      );
    }
    return Scaffold(
      body: child,
      bottomNavigationBar: AppTabBar(
        tabs: tabs,
        selected: index,
        onSelect: (i) => context.go(tabs[i].path),
      ),
    );
  }
}

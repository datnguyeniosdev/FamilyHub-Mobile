import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart' hide Text;

import 'nav_tabs.dart';

/// Floating pill tab bar. The selected tab is pushed in as a whole (icon and label together).
/// Sits in the Scaffold's bottom slot, so it never covers content.
class AppTabBar extends StatelessWidget {
  const AppTabBar({
    required this.tabs,
    required this.selected,
    required this.onSelect,
    super.key,
  });
  final List<NavTab> tabs;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 8),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(32),
          boxShadow: t.soft(0.7),
        ),
        child: Row(
          children: [
            for (var i = 0; i < tabs.length; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: i == selected,
                  label: translate(tabs[i].label),
                  excludeSemantics: true,
                  onTap: () => onSelect(i),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelect(i),
                    child: AnimatedContainer(
                      duration: reduce
                          ? Duration.zero
                          : const Duration(milliseconds: 160),
                      curve: Curves.easeOut,
                      constraints: const BoxConstraints(minHeight: 58),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        gradient: i == selected ? t.inset : null,
                        borderRadius: BorderRadius.circular(26),
                      ),
                      child: Column(
                        // min: in the Scaffold's bottom slot the height is otherwise unbounded (a full-screen bar).
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AppIconView(
                            tabs[i].icon,
                            size: AppIconSize.standard,
                            color: i == selected ? t.accent : t.textSecondary,
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              tabs[i].label,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: i == selected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: i == selected
                                    ? t.accent
                                    : t.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

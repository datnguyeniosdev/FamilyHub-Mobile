import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart' hide Text;

import 'inbox_bell.dart';
import 'mode_button.dart';

/// Header buttons in ONE compact pill (style + inbox) instead of two loose icons.
/// Each target stays 48 pt (56 pt in Senior); the pill only removes the extra gaps.
class HeaderActions extends StatelessWidget {
  const HeaderActions({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(28),
        boxShadow: t.soft(0.35),
        border: t.edge,
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [ModeButton(), InboxBell()],
        ),
      ),
    );
  }
}

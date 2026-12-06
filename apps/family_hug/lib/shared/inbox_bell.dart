import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/activity/presentation/activity_controller.dart';

/// Header entry to the inbox (spec V3 navigation: inbox lives in the header, not in the tab bar).
class InboxBell extends ConsumerWidget {
  const InboxBell({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadCountProvider);
    return AppNavigationButton(
      role: NavigationButtonRole.notifications,
      style: NavigationButtonStyle.plain,
      label: translate(
        unread > 0 ? 'Thông báo, $unread chưa đọc' : 'Thông báo',
      ),
      badge: unread,
      onPressed: () => context.push('/inbox'),
    );
  }
}

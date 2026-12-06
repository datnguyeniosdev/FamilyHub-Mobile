import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/family_setup/presentation/setup_screens.dart'
    show modeHint, modeIcon, modeTitle;
import '../features/session/session_controller.dart';
import 'page.dart';

/// Header button on every Home: opens a sheet to change the interface style in one tap.
/// Style only changes the look, never permissions (spec: modes are needs-based).
class ModeButton extends ConsumerWidget {
  const ModeButton({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => AppNavigationButton(
    role: NavigationButtonRole.settings,
    style: NavigationButtonStyle.plain,
    label: translate('Kiểu giao diện'),
    onPressed: () => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _ModeSheet(),
    ),
  );
}

class _ModeSheet extends ConsumerWidget {
  const _ModeSheet();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(sessionProvider.select((s) => s.mode));
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Kiểu giao diện',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const Gap(4),
            Text(
              'Chọn kiểu hợp với bạn. Đổi ngay, không cần khởi động lại.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const Gap(16),
            for (final m in AppThemeMode.values) ...[
              ChoiceCard(
                title: modeTitle(m),
                subtitle: modeHint(m),
                icon: modeIcon(m),
                selected: current == m,
                // One tap changes the look and closes the sheet.
                onTap: () {
                  ref.read(sessionProvider.notifier).setMode(m);
                  Navigator.of(context).pop();
                },
              ),
              const Gap(10),
            ],
            // No avatar on Home any more: profile and settings are one row away from here.
            SettingRow(
              title: 'Hồ sơ và cài đặt',
              icon: AppIcon.user,
              onTap: () {
                Navigator.of(context).pop();
                context.push('/profile');
              },
            ),
          ],
        ),
      ),
    );
  }
}

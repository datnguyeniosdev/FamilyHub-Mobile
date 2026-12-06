import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../shared/page.dart';
import '../../../shared/strings.dart';
import '../../home/presentation/home_screen.dart' show sosLabel, sosSub;
import '../../settings/presentation/settings_controller.dart';
import 'sos_controller.dart';

/// J01 Emergency access: call someone, or ask for help. The two are different and kept apart (spec F11):
/// a call opens the system dialer and never claims it connected; "Cần giúp" sends a request to the family.
class EmergencyScreen extends ConsumerWidget {
  const EmergencyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contacts = ref.watch(settingsControllerProvider).contacts;
    final dial = ref.read(dialerProvider);
    final sos = ref.watch(sosControllerProvider);
    final sent = sos.button == EmergencyButtonState.sent;
    final status = ref.watch(sosStatusProvider);
    return PageScaffold(
      title: S.sosHelp,
      closeInstead: true,
      children: [
        const SectionTitle('Gọi'),
        // Country-specific number: Vietnam. Not hard-coded 911 (spec F11); change with the release market.
        AppButton(
          label: S.call115,
          icon: AppIcon.phone,
          variant: AppButtonVariant.danger,
          onPressed: () => dial.dial('115'),
        ),
        const Gap(8),
        Text(S.sosDisclaimer, style: Theme.of(context).textTheme.bodyMedium),
        const SectionTitle('Gọi người thân'),
        if (contacts.isEmpty)
          const EmptyState(
            title: 'Chưa có liên hệ',
            message: 'Thêm ít nhất một người để gọi nhanh.',
            icon: AppIcon.phone,
          ),
        for (final c in contacts) ...[
          SettingRow(
            title: c.name,
            subtitle: c.phone,
            avatarName: c.name,
            trailing: const AppIconView(AppIcon.phone, size: 24),
            onTap: () => dial.dial(c.phone),
          ),
          const Gap(8),
        ],
        if (contacts.isEmpty)
          AppButton(
            label: 'Thêm liên hệ',
            icon: AppIcon.plus,
            variant: AppButtonVariant.secondary,
            onPressed: () => context.push('/settings/contacts'),
          ),
        const SectionTitle('Gửi yêu cầu giúp đỡ'),
        Text(
          'Báo cho cả nhà biết bạn cần giúp. Khác với cuộc gọi: người thân nhận tin và xác nhận đã nhận.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const Gap(10),
        // One tap, in place. No confirm step (product decision); timeout + Fibonacci retry live in the controller.
        TonalActionBar(
          label: sent ? S.reportedFamily : sosLabel(sos),
          sublabel: sent ? 'lúc ${hm(sos.receivedAt)}' : sosSub(sos),
          icon: sent ? AppIcon.check : AppIcon.sos,
          tone: ActionTone.sos,
          onPressed: ref.read(sosControllerProvider.notifier).send,
        ),
        if (sent) ...[
          const Gap(8),
          // Server mode: what has really happened so far, updated in place. Never claims help is coming.
          if (status != null) ...[
            AppCard(
              child: Row(
                children: [
                  AppIconView(
                    status.suggestCall ? AppIcon.alert : AppIcon.check,
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      status.label,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ),
                ],
              ),
            ),
            if (status.suggestCall) ...[
              const Gap(8),
              AppButton(
                label: S.call115,
                icon: AppIcon.phone,
                variant: AppButtonVariant.danger,
                onPressed: () => dial.dial('115'),
              ),
            ],
            const Gap(8),
          ],
          Text(S.sosNotRead, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ],
    );
  }
}

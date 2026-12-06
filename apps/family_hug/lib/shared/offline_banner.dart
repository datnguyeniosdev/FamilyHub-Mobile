import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/checkin/presentation/checkin_controller.dart';
import '../features/sos/presentation/sos_controller.dart';
import 'page.dart';

/// Shown on Home when something did not reach the family (spec section 10: offline banner, no fake data).
/// It states facts only: what is waiting and what to do. It disappears once everything was accepted.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ci = ref.watch(checkInControllerProvider('oc-demo')).value?.button;
    final sos = ref.watch(sosControllerProvider).button;
    final sosFailed = sos == EmergencyButtonState.failed;
    final waiting = ci == CheckInButtonState.queued;
    final failed = ci == CheckInButtonState.failed;
    if (!sosFailed && !waiting && !failed) return const SizedBox.shrink();
    final text = sosFailed
        ? 'Chưa gửi được Cần giúp. Hãy gọi trực tiếp, hoặc thử lại.'
        : (waiting
              ? 'Chưa gửi tới gia đình. Sẽ tự gửi lại khi có mạng.'
              : 'Chưa gửi được xác nhận. Chạm nút để thử lại.');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        liveRegion: true,
        container: true,
        child: AppCard(
          tint: const [AppColors.warningTint, AppColors.warningTint],
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const AppIconView(
                AppIcon.wifiOff,
                size: 22,
                color: AppColors.warningInk,
              ),
              const Gap(0),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(
                    color: AppColors.warningInk,
                    fontWeight: FontWeight.w600,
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

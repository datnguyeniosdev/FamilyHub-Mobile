import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../settings/presentation/settings_controller.dart';
import '../../../shared/page.dart';
import '../../../shared/strings.dart';
import 'checkin_controller.dart';

/// F01 Focused check-in (spec F06): one question, one button, in the same place for every state.
/// No tab bar, no SOS, no extra CTA. Back works. Nothing navigates after the tap.
class CheckInFocusedScreen extends ConsumerWidget {
  const CheckInFocusedScreen({required this.occurrenceId, super.key});
  final String occurrenceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(checkInControllerProvider(occurrenceId));
    // F01: Back only. No title, no tabs, no SOS or second button, so the one check-in button owns the screen.
    final page = Column(
      children: [
        AppFocusedHeader(onBack: () => popOr(context, '/')),
        Expanded(
          child: SafeArea(
            top: false,
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: AppButton(
                  label: S.retry,
                  onPressed: () =>
                      ref.invalidate(checkInControllerProvider(occurrenceId)),
                ),
              ),
              data: (s) => FillScroll(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Column(
                  children: [
                    Text(
                      s.occurrence.question,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    const Spacer(),
                    // The hero button is the only focal point: no supporting icon or illustration above it.
                    CheckInButton(
                      haptics: ref.watch(settingsControllerProvider).haptics,
                      state: s.button,
                      icon: s.occurrence.icon,
                      label: s.label,
                      sublabel: s.sublabel,
                      diameter: context.tokens.checkIn,
                      onPressed: () => ref
                          .read(
                            checkInControllerProvider(occurrenceId).notifier,
                          )
                          .confirm(),
                    ),
                    const SizedBox(height: 16),
                    const Spacer(),
                    // Status line lives in a fixed slot so the button never moves.
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _status(s),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${S.recipients}: ${s.occurrence.recipients.join(', ')}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
    return Scaffold(body: page);
  }

  static String _status(CheckInUiState s) => switch (s.button) {
    CheckInButtonState.pending => 'Chạm nút để báo cho gia đình.',
    CheckInButtonState.submitting => 'Đang gửi tới gia đình…',
    CheckInButtonState.confirmed => S.familyReceived,
    CheckInButtonState.alreadyConfirmed => S.alreadyBanner,
    CheckInButtonState.queued => S.notDeliveredYet,
    CheckInButtonState.failed => S.failedBanner,
    CheckInButtonState.notDue => 'Chưa đến giờ. Chưa cần xác nhận lúc này.',
    CheckInButtonState.expired => S.expiredBanner,
  };
}

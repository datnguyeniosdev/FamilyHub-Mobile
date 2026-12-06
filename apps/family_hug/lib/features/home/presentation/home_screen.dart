import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../shared/adaptive.dart';
import '../../../shared/header_actions.dart';
import '../../../shared/offline_banner.dart';
import '../../../shared/page.dart' show hm;
import '../../../shared/strings.dart';
import '../../checkin/presentation/checkin_controller.dart';
import '../../family/presentation/admin_screens.dart';
import '../../session/domain/session.dart';
import '../../session/session_controller.dart';
import '../../settings/presentation/settings_controller.dart';
import '../../sos/presentation/sos_controller.dart';

const _demoOccurrence = 'oc-demo';

/// SOS button text per state. Sending and retrying are shown, failure says to call directly.
String sosLabel(SosUiState s) => switch (s.button) {
  EmergencyButtonState.sending => S.sending,
  EmergencyButtonState.failed => 'Chưa gửi được',
  _ => S.needHelp,
};

String? sosSub(SosUiState s) => switch (s.button) {
  EmergencyButtonState.sending when s.retrying => 'Thử lại lần ${s.attempt}',
  EmergencyButtonState.failed => 'Hãy gọi trực tiếp, hoặc chạm để thử lại',
  _ => null,
};

/// Same app for everyone. Role picks the Home; theme mode (set by the user) only restyles it.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (session.role.seesFamily) return const AdminHome();
    return const _MemberHome();
  }
}

/// E01 Member Home: ONE minimal layout for Standard, Senior and Kids (spec F05, "tối giản").
///   greeting  ·  the question  ·  the check-in button  ·  Call | Help
/// One focal point (the button), no cards, no side sections, no decoration. The style only changes sizes (tokens).
/// Check-in, Call and Help are one tap, in place, in every style.
/// Flat: one column. Half-open with a horizontal fold: read above the fold, touch below it, nothing on the hinge.
Widget _tabletopSplit(
  BuildContext context,
  Rect? fold, {
  required List<Widget> top,
  required List<Widget> bottom,
}) => fold == null
    ? Column(children: [...top, ...bottom])
    : Column(
        children: [
          SizedBox(
            height: (fold.top - MediaQuery.viewPaddingOf(context).top - 8)
                .clamp(0.0, double.infinity),
            child: Column(children: top),
          ),
          SizedBox(height: fold.height),
          Expanded(child: Column(children: bottom)),
        ],
      );

class _MemberHome extends ConsumerWidget {
  const _MemberHome();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fold = tabletopFold(context);
    final kids =
        ref.watch(sessionProvider.select((s) => s.mode)) == AppThemeMode.kids;
    final async = ref.watch(checkInControllerProvider(_demoOccurrence));
    final name = ref.watch(sessionProvider).displayName;
    final sos = ref.watch(sosControllerProvider);
    final sosSent = sos.button == EmergencyButtonState.sent;
    final dial = ref.read(dialerProvider);
    final primary = ref.watch(settingsControllerProvider).primary;
    final help = ref.read(sosControllerProvider.notifier);

    return Scaffold(
      body: ContentSafeArea(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: AppButton(
              label: S.retry,
              onPressed: () =>
                  ref.invalidate(checkInControllerProvider(_demoOccurrence)),
            ),
          ),
          data: (s) => LayoutBuilder(
            // The button takes what is left after greeting, question and the Call/Help row, so all of it
            // is on screen without scrolling, even on a small phone.
            builder: (context, box) => Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: CustomScrollView(
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _tabletopSplit(
                      context,
                      fold,
                      top: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    S.goodMorning,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodyLarge,
                                  ),
                                  Text(
                                    kids ? 'Chào $name!' : name,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.headlineMedium,
                                  ),
                                ],
                              ),
                            ),
                            const HeaderActions(),
                          ],
                        ),
                        const OfflineBanner(),
                        const Spacer(),
                        Text(
                          s.occurrence.question,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineLarge,
                        ),
                        const SizedBox(height: 28),
                      ],
                      bottom: [
                        CheckInButton(
                          haptics: ref
                              .watch(settingsControllerProvider)
                              .haptics,
                          state: s.button,
                          icon: s.occurrence.icon,
                          label: s.label,
                          sublabel: s.sublabel,
                          diameter:
                              (box.maxHeight -
                                      (context.tokens.h1 > 36 ? 448 : 300))
                                  .clamp(120.0, context.tokens.checkIn),
                          onPressed: () => ref
                              .read(
                                checkInControllerProvider(
                                  _demoOccurrence,
                                ).notifier,
                              )
                              .confirm(),
                        ),
                        const Spacer(),
                        Row(
                          children: [
                            Expanded(
                              child: QuietAction(
                                label: primary == null ? 'Thêm số' : S.call,
                                sublabel: primary?.name,
                                icon: AppIcon.phone,
                                tone: QuietTone.call,
                                compact: true,
                                onPressed: () => primary == null
                                    ? context.push('/settings/contacts')
                                    : dial.dial(primary.phone),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: QuietAction(
                                label: sosSent
                                    ? (kids ? 'Đã báo' : S.reportedFamily)
                                    : sosLabel(sos),
                                sublabel: sosSent
                                    ? 'lúc ${hm(sos.receivedAt)}'
                                    : sosSub(sos),
                                icon: sosSent ? AppIcon.check : AppIcon.sos,
                                tone: QuietTone.emergency,
                                compact: true,
                                onPressed: help.send,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

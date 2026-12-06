import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../shared/adaptive.dart';
import '../../../shared/page.dart';
import '../../family/domain/family.dart';
import '../../family/presentation/family_controller.dart';
import '../../session/domain/session.dart';
import '../../session/session_controller.dart';
import '../domain/activity.dart';
import 'activity_controller.dart';

/// Human text for an event. "Bạn" when the event is the current user's own.
({String title, String detail, AppIcon icon, StatusTone tone}) describe(
  WidgetRef ref,
  ActivityEvent e,
) {
  final me = ref.read(sessionProvider).userId;
  final n = e.memberId == me
      ? 'Bạn'
      : (ref.read(rosterProvider).byId(e.memberId)?.name ?? 'Thành viên');
  return switch (e.kind) {
    EventKind.confirmed => (
      title: '$n đã xác nhận',
      detail: 'Đã xác nhận lúc ${hm(e.at)}',
      icon: AppIcon.check,
      tone: StatusTone.ok,
    ),
    EventKind.reminderSent => (
      title: 'Đã nhắc $n',
      detail: 'Nhắc xác nhận lúc ${hm(e.at)}',
      icon: AppIcon.bell,
      tone: StatusTone.info,
    ),
    EventKind.overdue => (
      title: '$n chưa xác nhận',
      detail:
          'Quá hạn so với giờ hẹn. Chưa xác nhận không có nghĩa là có sự cố, hãy gọi để hỏi thăm.',
      icon: AppIcon.alert,
      tone: StatusTone.late,
    ),
    EventKind.sosSent => (
      title: '$n cần giúp',
      detail: 'Đã gửi Cần giúp lúc ${hm(e.at)}',
      icon: AppIcon.sos,
      tone: StatusTone.sos,
    ),
    EventKind.sosAcknowledged => (
      title: 'Đã nhận tin SOS',
      detail: 'Có người đã nhận tin lúc ${hm(e.at)}',
      icon: AppIcon.check,
      tone: StatusTone.ok,
    ),
    EventKind.quickConfirmed => (
      title: '$n tự báo: ${e.note ?? 'Đã báo'}',
      detail: 'Tự báo không theo lịch lúc ${hm(e.at)} · nguồn: thủ công',
      icon: AppIcon.check,
      tone: StatusTone.ok,
    ),
    EventKind.joined => (
      title: '$n đã tham gia gia đình',
      detail: 'Tham gia lúc ${hm(e.at)}',
      icon: AppIcon.users,
      tone: StatusTone.mute,
    ),
  };
}

String dayLabel(DateTime d, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = today.difference(day).inDays;
  return diff == 0 ? 'Hôm nay' : (diff == 1 ? 'Hôm qua' : dmy(d));
}

enum _Filter { all, sos, overdue }

bool _match(_Filter f, ActivityEvent e) => switch (f) {
  _Filter.all => true,
  _Filter.sos =>
    e.kind == EventKind.sosSent || e.kind == EventKind.sosAcknowledged,
  _Filter.overdue => e.kind == EventKind.overdue,
};

/// Grouped, filterable list used by I01 and K01 and K02.
class _EventList extends ConsumerWidget {
  const _EventList({
    required this.events,
    required this.onTap,
    this.header = const [],
    this.emptyTitle = 'Chưa có hoạt động nào',
  });

  /// Rendered at the top of the same scroll view, so large text never overflows.
  final List<Widget> header;
  final List<ActivityEvent> events;
  final void Function(ActivityEvent) onTap;
  final String emptyTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.read(clockProvider).now();
    final children = <Widget>[...header];
    if (events.isEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: 24),
          child: EmptyState(
            title: emptyTitle,
            message: 'Khi có người xác nhận hoặc cần giúp, bạn sẽ thấy ở đây.',
            icon: AppIcon.bell,
          ),
        ),
      );
    }
    String? last;
    for (final e in events) {
      final label = dayLabel(e.at, now);
      if (label != last) {
        children.add(SectionTitle(label));
        last = label;
      }
      final d = describe(ref, e);
      children
        ..add(
          SettingRow(
            title: d.title,
            subtitle: hm(e.at),
            icon: d.icon,
            trailing: e.read
                ? const AppIconView(AppIcon.chevronRight, size: 22)
                : Semantics(
                    label: 'Chưa đọc',
                    child: Container(
                      key: const ValueKey('unread'),
                      width: 12,
                      height: 12,
                      decoration: const BoxDecoration(
                        color: AppColors.emergency,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
            onTap: () => onTap(e),
          ),
        )
        ..add(const Gap(8));
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: children,
    );
  }
}

Widget _filters(_Filter value, ValueChanged<_Filter> on) => Padding(
  padding: const EdgeInsets.fromLTRB(0, 4, 0, 0),
  child: Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      ChoiceChip(
        label: const Text('Tất cả'),
        selected: value == _Filter.all,
        onSelected: (_) => on(_Filter.all),
      ),
      ChoiceChip(
        label: const Text('Cần giúp'),
        selected: value == _Filter.sos,
        onSelected: (_) => on(_Filter.sos),
      ),
      ChoiceChip(
        label: const Text('Quá hạn'),
        selected: value == _Filter.overdue,
        onSelected: (_) => on(_Filter.overdue),
      ),
    ],
  ),
);

Widget _async(
  WidgetRef ref,
  AsyncValue<List<ActivityEvent>> v,
  Widget Function(List<ActivityEvent>) data,
) => v.when(
  loading: () => const Center(child: CircularProgressIndicator()),
  error: (_, _) => Center(
    child: AppButton(
      label: 'Thử lại',
      onPressed: () => ref.invalidate(activityControllerProvider),
    ),
  ),
  data: data,
);

/// I01 Inbox.
class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({super.key});
  @override
  ConsumerState<InboxScreen> createState() => _InboxState();
}

class _InboxState extends ConsumerState<InboxScreen> {
  _Filter _f = _Filter.all;
  @override
  Widget build(BuildContext context) {
    final isAdmin = ref.watch(sessionProvider).role.seesFamily;
    final overdue = isAdmin
        ? (ref.watch(familyControllerProvider).value?.overdue ?? 0)
        : 0;
    return ScreenFrame(
      title: 'Thông báo',
      actions: [
        AppNavigationButton(
          role: NavigationButtonRole.done,
          style: NavigationButtonStyle.plain,
          text: 'Đọc hết',
          label: 'Đọc hết',
          onPressed: () =>
              ref.read(activityControllerProvider.notifier).markAllRead(),
        ),
      ],
      body: ContentSafeArea(
        child: _async(
          ref,
          ref.watch(visibleActivityProvider),
          (all) => _EventList(
            header: [
              if (overdue > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 4, 0, 8),
                  child: SettingRow(
                    title: '$overdue người quá hạn xác nhận',
                    subtitle: 'Gọi hoặc nhắc ngay',
                    icon: AppIcon.alert,
                    onTap: () => context.push('/inbox/overdue'),
                  ),
                ),
              _filters(_f, (f) => setState(() => _f = f)),
            ],
            events: [
              for (final e in all)
                if (_match(_f, e)) e,
            ],
            onTap: (e) => context.push('/inbox/${e.id}'),
          ),
        ),
      ),
    );
  }
}

/// I02 Notification detail: marks it read, offers the next action for its kind.
class NotificationDetailScreen extends ConsumerStatefulWidget {
  const NotificationDetailScreen({required this.id, super.key});
  final String id;
  @override
  ConsumerState<NotificationDetailScreen> createState() => _DetailState();
}

class _DetailState extends ConsumerState<NotificationDetailScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(activityControllerProvider.notifier).markRead(widget.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = ref
        .watch(activityControllerProvider)
        .value
        ?.where((x) => x.id == widget.id)
        .firstOrNull;
    if (e == null) {
      return const PageScaffold(
        title: 'Thông báo',
        children: [EmptyState(title: 'Không tìm thấy thông báo')],
      );
    }
    final d = describe(ref, e);
    final isAdmin = ref.watch(sessionProvider).role.seesFamily;
    final member = ref.read(rosterProvider).byId(e.memberId);
    final fam = ref.watch(familyControllerProvider).value?.member(e.memberId);
    final isMe = e.memberId == ref.read(sessionProvider).userId;
    return PageScaffold(
      title: 'Thông báo',
      children: [
        AppCard(
          tint: e.kind == EventKind.sosSent
              ? const [AppColors.emergencyTint, Color(0xFFF5CBC6)]
              : const [Color(0xFFE4F0E4), Color(0xFFD3E7D6)],
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppIconView(d.icon, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      d.title,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    Text(
                      '${dayLabel(e.at, ref.read(clockProvider).now())} · ${hm(e.at)}',
                    ),
                    const Gap(8),
                    Text(d.detail),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Gap(16),
        // Project rule: act right here. Call and "I got it" are in place; no jump to another screen.
        if (e.kind == EventKind.sosSent) ...[
          if (member != null && !isMe) ...[
            AppButton(
              label: 'Gọi ${member.name}',
              icon: AppIcon.phone,
              variant: AppButtonVariant.danger,
              onPressed: () => ref.read(dialerProvider).dial(member.phone),
            ),
            const Gap(),
          ],
          Builder(
            builder: (_) {
              final me = ref.read(sessionProvider).userId;
              final mine = e.acks.where((a) => a.memberId == me).firstOrNull;
              return AppButton(
                label: mine == null
                    ? 'Tôi đã nhận tin'
                    : 'Bạn đã nhận lúc ${hm(mine.at)}',
                icon: mine == null ? AppIcon.eye : AppIcon.check,
                variant: AppButtonVariant.secondary,
                onPressed: mine == null
                    ? () => ref
                          .read(activityControllerProvider.notifier)
                          .acknowledgeSos(e.id)
                    : null,
              );
            },
          ),
        ],
        if (member != null && !isMe && e.kind != EventKind.sosSent) ...[
          AppButton(
            label: 'Gọi ${member.name}',
            icon: AppIcon.phone,
            onPressed: () => ref.read(dialerProvider).dial(member.phone),
          ),
          if (isAdmin &&
              fam != null &&
              fam.status != MemberStatus.confirmed) ...[
            const Gap(),
            AppButton(
              label: switch (fam.reminder) {
                ReminderState.sent => 'Đã nhắc lúc ${hm(fam.remindedAt)}',
                ReminderState.sending => 'Đang gửi…',
                ReminderState.failed => 'Chưa nhắc được. Thử lại',
                ReminderState.idle => 'Nhắc nhở',
              },
              icon: AppIcon.bell,
              variant: AppButtonVariant.secondary,
              onPressed: fam.reminder == ReminderState.sending
                  ? null
                  : () => ref
                        .read(familyControllerProvider.notifier)
                        .remind(fam.id),
            ),
          ],
        ],
        const Gap(),
        if (isAdmin || isMe)
          SettingRow(
            title: 'Xem lịch sử',
            icon: AppIcon.clock,
            onTap: () => context.push('/history/member/${e.memberId}'),
          ),
        const Gap(8),
        SettingRow(
          title: 'Chi tiết kỹ thuật',
          icon: AppIcon.info,
          onTap: () => context.push('/history/event/${e.id}'),
        ),
      ],
    );
  }
}

/// I03 Overdue alert: who is late, with one-tap call and one-tap remind.
class OverdueAlertScreen extends ConsumerWidget {
  const OverdueAlertScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = ref.watch(familyControllerProvider).value;
    final late =
        o?.members.where((m) => m.status == MemberStatus.overdue).toList() ??
        const <FamilyMember>[];
    return PageScaffold(
      title: 'Cảnh báo quá hạn',
      children: [
        if (late.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 40),
            child: EmptyState(
              title: 'Không có ai quá hạn',
              message: 'Mọi người đã xác nhận hoặc chưa đến giờ.',
              icon: AppIcon.check,
            ),
          )
        else ...[
          const AppCard(
            child: Text(
              'Chưa xác nhận không có nghĩa là có sự cố. Hãy gọi để hỏi thăm.',
            ),
          ),
          const Gap(),
          for (final m in late) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      AppAvatar(name: m.name, size: 48),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 17,
                              ),
                            ),
                            Text('${m.timeLabel} · ${m.question}'),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Gap(8),
                  const StatusChip(
                    label: 'Quá hạn',
                    tone: StatusTone.late,
                    icon: AppIcon.alert,
                  ),
                  const Gap(12),
                  Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          label: 'Gọi',
                          icon: AppIcon.phone,
                          onPressed: () =>
                              ref.read(dialerProvider).dial(m.phone),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AppButton(
                          label: switch (m.reminder) {
                            ReminderState.sent => 'Đã nhắc ${hm(m.remindedAt)}',
                            ReminderState.sending => 'Đang gửi…',
                            ReminderState.failed => 'Thử lại',
                            ReminderState.idle => 'Nhắc',
                          },
                          variant: AppButtonVariant.secondary,
                          icon: m.reminder == ReminderState.sent
                              ? AppIcon.check
                              : AppIcon.bell,
                          onPressed: m.reminder == ReminderState.sending
                              ? null
                              : () => ref
                                    .read(familyControllerProvider.notifier)
                                    .remind(m.id),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Gap(),
          ],
        ],
      ],
    );
  }
}

/// J04 Receive SOS. Call and "I got it" are one tap, in place; receipts are explicit (BR-05).
class SosIncomingScreen extends ConsumerWidget {
  const SosIncomingScreen({required this.id, super.key});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref
        .watch(activityControllerProvider)
        .value
        ?.where((x) => x.id == id)
        .firstOrNull;
    if (e == null || e.kind != EventKind.sosSent) {
      return const PageScaffold(
        title: 'Cần giúp',
        children: [EmptyState(title: 'Không tìm thấy tin cần giúp')],
      );
    }
    final me = ref.read(sessionProvider).userId;
    final sender = ref.read(rosterProvider).byId(e.memberId);
    final name = e.memberId == me ? 'Bạn' : (sender?.name ?? 'Thành viên');
    final mine = e.acks.where((a) => a.memberId == me).firstOrNull;
    final roster = ref.read(rosterProvider);
    return PageScaffold(
      title: 'Cần giúp',
      children: [
        AppCard(
          tint: const [AppColors.emergencyTint, Color(0xFFF5CBC6)],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppIconView(AppIcon.sos, size: 40, color: context.tokens.danger),
              const Gap(8),
              Text(
                '$name cần giúp',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: context.tokens.danger,
                ),
              ),
              Text(
                'Gửi lúc ${hm(e.at)} (giờ máy chủ)',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
        const Gap(16),
        if (sender != null && e.memberId != me) ...[
          AppButton(
            label: 'Gọi ${sender.name}',
            icon: AppIcon.phone,
            variant: AppButtonVariant.danger,
            onPressed: () => ref.read(dialerProvider).dial(sender.phone),
          ),
          const Gap(),
        ],
        AppButton(
          label: mine == null
              ? 'Tôi đã nhận tin'
              : 'Bạn đã nhận lúc ${hm(mine.at)}',
          icon: mine == null ? AppIcon.eye : AppIcon.check,
          variant: AppButtonVariant.secondary,
          onPressed: mine == null
              ? () => ref
                    .read(activityControllerProvider.notifier)
                    .acknowledgeSos(e.id)
              : null,
        ),
        const SectionTitle('Ai đã nhận'),
        if (e.acks.isEmpty)
          const AppCard(
            child: Text('Chưa ai xác nhận đã nhận tin. Hãy gọi ngay nếu cần.'),
          )
        else
          for (final a in e.acks) ...[
            SettingRow(
              title: a.memberId == me
                  ? 'Bạn'
                  : (roster.byId(a.memberId)?.name ?? 'Thành viên'),
              subtitle: 'Đã nhận lúc ${hm(a.at)}',
              icon: AppIcon.check,
            ),
            const Gap(8),
          ],
        const Gap(),
        const AppCard(
          child: Text('Nếu người thân đang gặp nguy hiểm, hãy gọi 115 ngay.'),
        ),
        const Gap(),
        AppButton(
          label: 'Gọi 115',
          icon: AppIcon.phone,
          variant: AppButtonVariant.secondary,
          onPressed: () => ref.read(dialerProvider).dial('115'),
        ),
      ],
    );
  }
}

/// K01 Timeline.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});
  @override
  ConsumerState<HistoryScreen> createState() => _HistoryState();
}

class _HistoryState extends ConsumerState<HistoryScreen> {
  _Filter _f = _Filter.all;
  @override
  Widget build(BuildContext context) => ScreenFrame(
    title: 'Lịch sử',
    root: true,
    body: ContentSafeArea(
      child: _async(
        ref,
        ref.watch(visibleActivityProvider),
        (all) => _EventList(
          header: [_filters(_f, (f) => setState(() => _f = f))],
          events: [
            for (final e in all)
              if (_match(_f, e)) e,
          ],
          onTap: (e) => context.push('/history/event/${e.id}'),
        ),
      ),
    ),
  );
}

/// K02 One member's history.
class MemberHistoryScreen extends ConsumerWidget {
  const MemberHistoryScreen({required this.id, super.key});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final person = ref.read(rosterProvider).byId(id);
    final name = id == ref.read(sessionProvider).userId
        ? 'Bạn'
        : (person?.name ?? 'Thành viên');
    return ScreenFrame(
      title: 'Lịch sử · $name',
      body: ContentSafeArea(
        child: _async(ref, ref.watch(visibleActivityProvider), (all) {
          final mine = [
            for (final e in all)
              if (e.memberId == id) e,
          ];
          final ok = mine.where((e) => e.kind == EventKind.confirmed).length;
          final late = mine.where((e) => e.kind == EventKind.overdue).length;
          return _EventList(
            header: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StatusChip(
                    label: '$ok lần xác nhận',
                    tone: StatusTone.ok,
                    icon: AppIcon.check,
                  ),
                  StatusChip(
                    label: '$late lần quá hạn',
                    tone: late > 0 ? StatusTone.late : StatusTone.mute,
                    icon: AppIcon.alert,
                  ),
                ],
              ),
            ],
            events: mine,
            emptyTitle: 'Chưa có hoạt động của $name',
            onTap: (e) => context.push('/history/event/${e.id}'),
          );
        }),
      ),
    );
  }
}

/// K03 Event detail for audit: server time, ids, receipts.
class EventDetailScreen extends ConsumerWidget {
  const EventDetailScreen({required this.id, super.key});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref
        .watch(activityControllerProvider)
        .value
        ?.where((x) => x.id == id)
        .firstOrNull;
    if (e == null) {
      return const PageScaffold(
        title: 'Chi tiết sự kiện',
        children: [EmptyState(title: 'Không tìm thấy sự kiện')],
      );
    }
    final d = describe(ref, e);
    final roster = ref.read(rosterProvider);
    return PageScaffold(
      title: 'Chi tiết sự kiện',
      children: [
        SettingRow(title: d.title, subtitle: d.detail, icon: d.icon),
        const Gap(8),
        SettingRow(
          title: 'Giờ máy chủ',
          subtitle: '${dmy(e.at)} ${hm(e.at)}',
          icon: AppIcon.clock,
        ),
        const Gap(8),
        SettingRow(title: 'Mã sự kiện', subtitle: e.id, icon: AppIcon.info),
        if (e.kind == EventKind.sosSent) ...[
          const SectionTitle('Đã nhận bởi'),
          if (e.acks.isEmpty)
            const AppCard(child: Text('Chưa ai xác nhận đã nhận.')),
          for (final a in e.acks) ...[
            SettingRow(
              title: roster.byId(a.memberId)?.name ?? 'Thành viên',
              subtitle: hm(a.at),
              icon: AppIcon.check,
            ),
            const Gap(8),
          ],
        ],
        const Gap(),
        const AppCard(
          child: Text(
            'Giờ do máy chủ ghi nhận, không phụ thuộc đồng hồ điện thoại.',
          ),
        ),
      ],
    );
  }
}

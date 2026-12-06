import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../shared/adaptive.dart';
import '../../../shared/header_actions.dart';
import '../../../shared/page.dart' show ScreenFrame, popOr;
import '../../../shared/strings.dart';
import '../../session/domain/session.dart';
import '../../session/session_controller.dart';
import '../domain/family.dart';
import 'family_controller.dart';

String _hm(DateTime? d) => d == null
    ? ''
    : '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Status is text + icon, never colour alone. "Pending" is not "unsafe": we never infer safety.
StatusChip _chip(FamilyMember m) => switch (m.status) {
  MemberStatus.confirmed => const StatusChip(
    label: 'Đã xác nhận',
    tone: StatusTone.ok,
    icon: AppIcon.check,
  ),
  MemberStatus.pending => const StatusChip(
    label: 'Chờ xác nhận',
    tone: StatusTone.wait,
    icon: AppIcon.clock,
  ),
  MemberStatus.overdue => const StatusChip(
    label: 'Quá hạn',
    tone: StatusTone.late,
    icon: AppIcon.alert,
  ),
};

/// Loading / error+retry wrapper shared by D01-D03.
class _Async extends ConsumerWidget {
  const _Async({required this.builder});
  final Widget Function(FamilyOverview) builder;
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(familyControllerProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: AppButton(
            label: S.retry,
            onPressed: () => ref.invalidate(familyControllerProvider),
          ),
        ),
        data: builder,
      );
}

class _MemberRow extends StatelessWidget {
  const _MemberRow(this.m, {required this.onTap});
  final FamilyMember m;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: AppCard(
        child: Row(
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
                  Text(
                    '${m.timeLabel} · ${m.question}',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 6),
                  _chip(m),
                ],
              ),
            ),
            const AppIconView(AppIcon.chevronRight, size: 22),
          ],
        ),
      ),
    ),
  );
}

/// Which person's detail the right pane shows on a wide screen (tablet landscape, desktop).
class _SelectedPerson extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String id) => state = id;
}

final _selectedPersonProvider = NotifierProvider<_SelectedPerson, String?>(
  _SelectedPerson.new,
);

/// D01 Overview. One glanceable screen: how many are done, waiting and overdue on ONE line, the most overdue first.
/// Tap anything for the detail. Wide screens show the detail beside the overview instead of a new screen.
class AdminHome extends ConsumerWidget {
  const AdminHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, box) {
          final split = SplitView.fits(box);
          final sel = ref.watch(_selectedPersonProvider);
          final overview = _Async(
            builder: (o) => ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                _Header(o),
                const SizedBox(height: 16),
                _Dashboard(
                  o,
                  onPick: split
                      ? (m) =>
                            ref.read(_selectedPersonProvider.notifier).set(m.id)
                      : null,
                  selectedId: split ? sel : null,
                ),
              ],
            ),
          );
          if (!split) return ContentWidth(child: overview);
          return SplitView(
            masterWidth: 340,
            master: overview,
            detail: sel == null
                ? const EmptyState(
                    title: 'Chọn một người',
                    message: 'Chi tiết hiện ở đây.',
                    icon: AppIcon.users,
                  )
                : MemberDetailScreen(
                    key: ValueKey(sel),
                    memberId: sel,
                    embedded: true,
                  ),
          );
        },
      ),
    ),
  );
}

class _Header extends ConsumerWidget {
  const _Header(this.o);
  final FamilyOverview o;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => context.push('/admin/switch'),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            o.name,
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          Text(
                            '${ref.watch(sessionProvider).role.title} · Hôm nay',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                    const AppIconView(AppIcon.chevronDown, size: 20),
                  ],
                ),
              ),
            ),
            const HeaderActions(),
          ],
        ),
        if (o.updatedAt != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 4),
            child: Text(
              'Cập nhật lúc ${_hm(o.updatedAt)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}

/// D02 Member status detail. Call and remind are one tap; remind updates in place.
class MemberDetailScreen extends ConsumerWidget {
  const MemberDetailScreen({
    required this.memberId,
    this.embedded = false,
    super.key,
  });
  final String memberId;

  /// Shown inside the right pane of the list-detail layout: no Back, the list stays on the left.
  final bool embedded;
  @override
  Widget build(BuildContext context, WidgetRef ref) => ScreenFrame(
    title: 'Chi tiết trạng thái',
    showBack: !embedded,
    body: ContentSafeArea(
      child: _Async(
        builder: (o) {
          final m = o.member(memberId);
          if (m == null) {
            return const Center(child: Text('Không tìm thấy thành viên'));
          }
          final label = switch (m.reminder) {
            ReminderState.idle => 'Nhắc nhở',
            ReminderState.sending => S.sending,
            ReminderState.sent => 'Đã nhắc lúc ${_hm(m.remindedAt)}',
            ReminderState.failed => 'Chưa nhắc được. Thử lại',
          };
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              AppCard(
                tint: const [Color(0xFFE4F0E4), Color(0xFFD3E7D6)],
                child: Row(
                  children: [
                    AppAvatar(name: m.name, size: 64),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.name,
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          Text('${m.question} · ${m.timeLabel}'),
                          const SizedBox(height: 8),
                          _chip(m),
                          if (m.status == MemberStatus.overdue) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Quá hạn ${overdueLabel(m.overdueMinutes)} · ${_levelText(m.level)}',
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              AppButton(
                label: 'Gọi ${m.name}',
                icon: AppIcon.phone,
                onPressed: () => ref.read(dialerProvider).dial(m.phone),
              ),
              const SizedBox(height: 12),
              AppButton(
                label: label,
                icon: m.reminder == ReminderState.sent
                    ? AppIcon.check
                    : AppIcon.bell,
                variant: AppButtonVariant.secondary,
                onPressed:
                    m.reminder == ReminderState.sending ||
                        !ref.watch(sessionProvider).role.canRemind
                    ? null
                    : () => ref
                          .read(familyControllerProvider.notifier)
                          .remind(m.id),
              ),
              const SizedBox(height: 16),
              // Spec: do not infer safety. State only what the server knows.
              const AppCard(
                child: Text(
                  'Chưa xác nhận không có nghĩa là có sự cố. Hãy gọi để hỏi thăm.',
                ),
              ),
              const SizedBox(height: 12),
              SettingRow(
                title: 'Xem lịch sử',
                icon: AppIcon.clock,
                onTap: () => context.push('/history/member/${m.id}'),
              ),
            ],
          );
        },
      ),
    ),
  );
}

/// D03 The list behind one part of the status line: overdue (most overdue first), waiting, or done.
/// Opened from the dashboard with `?f=overdue|pending|done`.
enum _Filter { overdue, pending, done }

_Filter _filterFrom(String? f) => switch (f) {
  'pending' => _Filter.pending,
  'done' => _Filter.done,
  _ => _Filter.overdue,
};

class PendingScreen extends ConsumerStatefulWidget {
  const PendingScreen({this.filter, super.key});
  final String? filter;
  @override
  ConsumerState<PendingScreen> createState() => _PendingState();
}

class _PendingState extends ConsumerState<PendingScreen> {
  late _Filter _f = _filterFrom(widget.filter);
  @override
  Widget build(BuildContext context) => ScreenFrame(
    title: switch (_f) {
      _Filter.overdue => 'Quá hạn',
      _Filter.pending => 'Chờ xác nhận',
      _Filter.done => 'Hoàn thành',
    },
    body: ContentSafeArea(
      child: _Async(
        builder: (o) {
          final list = switch (_f) {
            _Filter.overdue => o.overdueSorted, // the most overdue first
            _Filter.pending => [
              for (final m in o.members)
                if (m.status == MemberStatus.pending) m,
            ],
            _Filter.done => [
              for (final m in o.members)
                if (m.status == MemberStatus.confirmed) m,
            ],
          };
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              AppSegmentedControl<_Filter>(
                segments: {
                  _Filter.overdue: 'Quá hạn ${o.overdue}',
                  _Filter.pending: 'Chờ ${o.pending}',
                  _Filter.done: 'Xong ${o.confirmed}',
                },
                value: _f,
                onChanged: (v) => setState(() => _f = v),
              ),
              const SizedBox(height: 14),
              if (list.isEmpty)
                AppCard(
                  child: Text(switch (_f) {
                    _Filter.overdue => 'Không có ai quá hạn',
                    _Filter.pending => 'Không còn yêu cầu nào đang chờ.',
                    _Filter.done => 'Chưa có ai xác nhận.',
                  }),
                )
              else
                for (final m in list) ...[
                  if (_f == _Filter.overdue)
                    _OverdueRow(
                      m,
                      onTap: () => context.push('/admin/member/${m.id}'),
                    )
                  else
                    _MemberRow(
                      m,
                      onTap: () => context.push('/admin/member/${m.id}'),
                    ),
                  const SizedBox(height: 10),
                ],
            ],
          );
        },
      ),
    ),
  );
}

/// D04 Switch family: one tap selects and changes context for the whole app.
class FamilySwitchScreen extends ConsumerWidget {
  const FamilySwitchScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sel = ref.watch(selectedFamilyProvider);
    return ScreenFrame(
      title: 'Chuyển gia đình',
      body: ContentSafeArea(
        child: ref
            .watch(familiesProvider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: AppButton(
                  label: S.retry,
                  onPressed: () => ref.invalidate(familiesProvider),
                ),
              ),
              data: (fs) => ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  for (final f in fs) ...[
                    Semantics(
                      button: true,
                      selected: f.id == sel,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(24),
                        onTap: () => ref
                            .read(selectedFamilyProvider.notifier)
                            .select(f.id),
                        child: AppCard(
                          child: Row(
                            children: [
                              AppAvatar(name: f.name, size: 56),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      f.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 18,
                                      ),
                                    ),
                                    Text(
                                      '${f.roleLabel} · ${f.memberCount} thành viên',
                                    ),
                                    if (f.id == sel) ...[
                                      const SizedBox(height: 6),
                                      const StatusChip(
                                        label: 'Đang chọn',
                                        tone: StatusTone.ok,
                                        icon: AppIcon.check,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
      ),
    );
  }
}

/// The overview itself: "2 / 5 hoàn thành", one status line, then who is overdue, the most overdue first.
/// It has no action buttons. Call and Remind live in the person's detail.
class _Dashboard extends StatelessWidget {
  const _Dashboard(this.o, {this.onPick, this.selectedId});
  final FamilyOverview o;

  /// Wide screens: select a person for the side pane. Null: open the detail screen.
  final ValueChanged<FamilyMember>? onPick;
  final String? selectedId;

  static const _top = 3;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final late = o.overdueSorted;
    void list(String filter) => context.push('/admin/pending?f=$filter');
    void open(FamilyMember m) =>
        onPick != null ? onPick!(m) : context.push('/admin/member/${m.id}');
    if (o.members.isEmpty) {
      return const AppCard(
        child: Text('Chưa có thành viên. Hãy mời người thân tham gia.'),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          container: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('${o.confirmed}', style: theme.headlineLarge),
              const SizedBox(width: 8),
              Flexible(
                child: Text('/ ${o.total} hoàn thành', style: theme.bodyLarge),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        StatusBar(
          done: o.confirmed,
          waiting: o.pending,
          overdue: o.overdue,
          onDone: () => list('done'),
          onWaiting: () => list('pending'),
          onOverdue: () => list('overdue'),
        ),
        const SizedBox(height: 20),
        if (late.isEmpty)
          const AppCard(
            child: Row(
              children: [
                AppIconView(AppIcon.check, size: 22),
                SizedBox(width: 10),
                Expanded(child: Text('Không có ai quá hạn')),
              ],
            ),
          )
        else ...[
          Text('Quá hạn, lâu nhất lên đầu', style: theme.labelMedium),
          const SizedBox(height: 8),
          for (final m in late.take(_top)) ...[
            _OverdueRow(m, selected: m.id == selectedId, onTap: () => open(m)),
            const SizedBox(height: 8),
          ],
          if (late.length > _top)
            AppTextLink(
              '+${late.length - _top} người nữa',
              alignment: Alignment.centerLeft,
              onPressed: () => list('overdue'),
            ),
        ],
        const SizedBox(height: 8),
        AppTextLink(
          'Xem lịch sử',
          alignment: Alignment.centerLeft,
          onPressed: () => context.push('/history'),
        ),
      ],
    );
  }
}

Color _levelColor(BuildContext context, OverdueLevel l) {
  final dark = context.tokens.dark;
  return switch (l) {
    OverdueLevel.heavy => dark ? const Color(0xFFFFB4AB) : AppColors.emergency,
    OverdueLevel.medium => const Color(0xFFD9A22E),
    OverdueLevel.light =>
      dark ? const Color(0xFFB5C9BE) : const Color(0xFF788C80),
  };
}

String _levelText(OverdueLevel l) => switch (l) {
  OverdueLevel.heavy => 'Nặng',
  OverdueLevel.medium => 'Vừa',
  OverdueLevel.light => 'Nhẹ',
};

AppIcon _levelIcon(OverdueLevel l) =>
    l == OverdueLevel.light ? AppIcon.clock : AppIcon.alert;

/// An overdue person: a bar on the left (colour by level), name, what was asked, how long, and the level as text + icon.
class _OverdueRow extends StatelessWidget {
  const _OverdueRow(this.m, {required this.onTap, this.selected = false});
  final FamilyMember m;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = _levelColor(context, m.level);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(t.cardRadius),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: selected ? t.sage : t.surface,
            borderRadius: BorderRadius.circular(t.cardRadius),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 5,
                  decoration: BoxDecoration(
                    color: c,
                    borderRadius: BorderRadius.horizontal(
                      left: Radius.circular(t.cardRadius),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    child: Row(
                      children: [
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
                              Text(
                                m.question,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 4),
                              // Wrap, not Row: with big text the pieces drop to the next line instead of overflowing.
                              Wrap(
                                spacing: 10,
                                runSpacing: 2,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AppIconView(
                                        _levelIcon(m.level),
                                        size: 14,
                                        color: c,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        _levelText(m.level),
                                        style: TextStyle(
                                          color: t.dark ? c : t.text,
                                          fontSize: t.labelFont,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    overdueLabel(m.overdueMinutes),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: t.subFont,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        const AppIconView(AppIcon.chevronRight, size: 20),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

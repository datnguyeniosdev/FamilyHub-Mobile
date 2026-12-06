import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../shared/adaptive.dart';
import '../../../shared/page.dart';
import '../../members/domain/members.dart';
import '../../session/domain/session.dart';
import '../../session/session_controller.dart';
import '../../members/presentation/members_controller.dart';
import '../domain/schedules.dart';
import 'schedules_controller.dart';

List<Schedule> _filtered(WidgetRef ref, List<Schedule> all) {
  final now = ref.read(clockProvider).now();
  return switch (ref.watch(scheduleFilterProvider)) {
    ScheduleFilter.all => all,
    ScheduleFilter.active => [
      for (final s in all)
        if (!s.isPaused(now)) s,
    ],
    ScheduleFilter.paused => [
      for (final s in all)
        if (s.isPaused(now)) s,
    ],
  };
}

String _names(WidgetRef ref, List<String> ids) {
  final all = ref.watch(membersControllerProvider).value ?? const <Member>[];
  return ids
      .map((i) => all.where((m) => m.id == i).firstOrNull?.name ?? '?')
      .join(', ');
}

enum ScheduleFilter { all, active, paused }

class _SelectedSchedule extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String id) => state = id;
}

/// Which routine the right pane shows on a tablet.
final selectedScheduleProvider = NotifierProvider<_SelectedSchedule, String?>(
  _SelectedSchedule.new,
);

class _FilterNotifier extends Notifier<ScheduleFilter> {
  @override
  ScheduleFilter build() => ScheduleFilter.all;
  void set(ScheduleFilter f) => state = f;
}

final scheduleFilterProvider =
    NotifierProvider<_FilterNotifier, ScheduleFilter>(_FilterNotifier.new);

/// H01 Schedule list. Filter active / paused; pause and resume are one tap, in place.
class SchedulesScreen extends ConsumerWidget {
  const SchedulesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => LayoutBuilder(
    builder: (context, box) {
      // Tablet landscape: list and detail side by side. Otherwise tap opens the detail screen.
      final split = SplitView.fits(box);
      final sel = ref.watch(selectedScheduleProvider);
      final list = SafeArea(
        child: ref
            .watch(schedulesControllerProvider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: AppButton(
                  label: 'Thử lại',
                  onPressed: () => ref.invalidate(schedulesControllerProvider),
                ),
              ),
              data: (list) => list.isEmpty
                  ? const EmptyState(
                      title: 'Chưa có lịch nào',
                      message: 'Tạo lịch để nhắc người thân xác nhận mỗi ngày.',
                      icon: AppIcon.calendar,
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                      children: [
                        AppSegmentedControl<ScheduleFilter>(
                          segments: const {
                            ScheduleFilter.all: 'Tất cả',
                            ScheduleFilter.active: 'Đang chạy',
                            ScheduleFilter.paused: 'Tạm dừng',
                          },
                          value: ref.watch(scheduleFilterProvider),
                          onChanged: (v) =>
                              ref.read(scheduleFilterProvider.notifier).set(v),
                        ),
                        const Gap(12),
                        if (_filtered(ref, list).isEmpty)
                          const EmptyState(
                            title: 'Không có lịch nào',
                            message: 'Đổi bộ lọc để xem lịch khác.',
                            icon: AppIcon.calendar,
                          ),
                        for (final s in _filtered(ref, list)) ...[
                          Opacity(
                            opacity: s.active ? 1 : 0.55,
                            child: SettingRow(
                              selected: split && sel == s.id,
                              title: '${s.timeLabel} · ${s.question}',
                              subtitle:
                                  '${_names(ref, s.memberIds)} · ${s.daysLabel}${_pause(ref, s)}',
                              icon: s.kind.icon,
                              trailing: AppSwitch(
                                value: s.active,
                                onChanged:
                                    ref
                                        .watch(sessionProvider)
                                        .role
                                        .canManageSchedules
                                    ? (v) => ref
                                          .read(
                                            schedulesControllerProvider
                                                .notifier,
                                          )
                                          .setActive(s.id, v)
                                    : null,
                              ),
                              onTap: () => split
                                  ? ref
                                        .read(selectedScheduleProvider.notifier)
                                        .set(s.id)
                                  : context.push('/schedules/${s.id}'),
                            ),
                          ),
                          const Gap(10),
                        ],
                      ],
                    ),
            ),
      );
      return ScreenFrame(
        title: 'Lịch xác nhận',
        root: true,
        floatingActionButton:
            !ref.watch(sessionProvider).role.canManageSchedules
            ? null
            : FloatingActionButton.extended(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                onPressed: () => context.push('/schedules/new'),
                icon: const AppIconView(AppIcon.plus, color: Colors.white),
                label: const Text(
                  'Tạo lịch',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
        body: split
            ? SplitView(
                master: list,
                detail: sel == null
                    ? const EmptyState(
                        title: 'Chọn một lịch',
                        message: 'Chi tiết lịch hiện ở đây.',
                        icon: AppIcon.calendar,
                      )
                    : ScheduleDetailScreen(
                        key: ValueKey(sel),
                        id: sel,
                        embedded: true,
                      ),
              )
            : list,
      );
    },
  );
}

/// H02 Routine editor: one screen. Member, template, time, repeat, preview, Advanced sheet, sticky Save.
class ScheduleEditorScreen extends ConsumerStatefulWidget {
  const ScheduleEditorScreen({this.editId, super.key});

  /// Null = create.
  final String? editId;
  @override
  ConsumerState<ScheduleEditorScreen> createState() => _EditorState();
}

class _EditorState extends ConsumerState<ScheduleEditorScreen> {
  final _custom = TextEditingController();
  ScheduleDraft? _initial;
  bool _started = false;
  bool _saving = false;
  static const _quick = [360, 480, 720, 1080, 1260];

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(_start); // providers may not change while the tree builds
  }

  /// Loads the draft once: a new one, or a copy of the routine being edited.
  void _start() {
    if (!mounted || _started) return;
    final ctl = ref.read(draftControllerProvider.notifier);
    if (widget.editId == null) {
      ctl.start();
    } else {
      final existing = ref
          .read(schedulesControllerProvider.notifier)
          .byId(widget.editId!);
      if (existing == null) return; // list not loaded yet: build() retries
      ctl.start(existing);
    }
    final d = ref.read(draftControllerProvider);
    setState(() {
      _started = true;
      _initial = d;
      _custom.text = d.customQuestion;
    });
  }

  Future<bool> _discard() async => showAppConfirm(
    context,
    title: 'Bỏ thay đổi?',
    message: 'Các thay đổi chưa lưu sẽ mất.',
    cancelLabel: 'Tiếp tục sửa',
    confirmLabel: 'Bỏ thay đổi',
    destructive: true,
  );

  Future<void> _save(ScheduleDraft d) async {
    if (_saving) return;
    setState(() => _saving = true);
    await ref.read(draftControllerProvider.notifier).save();
    if (!mounted) return;
    _initial = d; // saved: nothing left to lose
    context.go('/schedules');
    toast(context, d.editingId.isEmpty ? 'Đã tạo lịch' : 'Đã lưu thay đổi');
  }

  @override
  Widget build(BuildContext context) {
    if (!_started) {
      // Deep link to an edit before the list loaded: retry when it does.
      ref.watch(schedulesControllerProvider);
      Future.microtask(_start);
      return const PageScaffold(
        title: 'Soạn lịch',
        children: [Center(child: CircularProgressIndicator())],
      );
    }
    final d = ref.watch(draftControllerProvider);
    final ctl = ref.read(draftControllerProvider.notifier);
    final members =
        ref.watch(membersControllerProvider).value ?? const <Member>[];
    final err =
        ScheduleRules.members(d.memberIds) ??
        ScheduleRules.question(d.kind, d.customQuestion) ??
        ScheduleRules.weekdays(d.weekdays);
    final dirty = !d.sameAs(_initial!);
    return PopScope(
      canPop: !dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _discard() && context.mounted) popOr(context, '/schedules');
      },
      child: PageScaffold(
        title: d.editingId.isEmpty ? 'Tạo lịch' : 'Chỉnh sửa lịch',
        cancelInstead: true,
        backFallback: '/schedules',
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (err != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  err,
                  style: TextStyle(
                    color: context.tokens.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            AppButton(
              label: 'Lưu lịch',
              loading: _saving,
              onPressed: err == null ? () => _save(d) : null,
            ),
          ],
        ),
        children: [
          const SectionTitle('Người nhận'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in members)
                FilterChip(
                  avatar: AppAvatar(name: m.name, size: 24),
                  label: Text(m.name),
                  selected: d.memberIds.contains(m.id),
                  onSelected: (_) => ctl.toggleMember(m.id),
                ),
            ],
          ),
          const SectionTitle('Loại xác nhận'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final k in CheckKind.values)
                ChoiceChip(
                  avatar: AppIconView(k.icon, size: 18),
                  label: Text(k.title),
                  selected: d.kind == k,
                  onSelected: (_) => ctl.update((x) => x.copyWith(kind: k)),
                ),
            ],
          ),
          if (d.kind == CheckKind.custom) ...[
            const Gap(12),
            AppTextField(
              label: 'Câu hỏi',
              hint: 'Ví dụ: Bạn đã ăn sáng chưa?',
              controller: _custom,
              maxLength: 60,
              onChanged: (v) =>
                  ctl.update((x) => x.copyWith(customQuestion: v)),
            ),
          ],
          const SectionTitle('Giờ'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final q in _quick)
                ChoiceChip(
                  label: Text(ScheduleRules.hm(q)),
                  selected: d.minutes == q,
                  onSelected: (_) => ctl.update((x) => x.copyWith(minutes: q)),
                ),
              ActionChip(
                label: Text(
                  _quick.contains(d.minutes)
                      ? 'Giờ khác'
                      : ScheduleRules.hm(d.minutes),
                ),
                onPressed: () async {
                  final t = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(
                      hour: d.minutes ~/ 60,
                      minute: d.minutes % 60,
                    ),
                  );
                  if (t != null) {
                    ctl.update(
                      (x) => x.copyWith(minutes: t.hour * 60 + t.minute),
                    );
                  }
                },
              ),
            ],
          ),
          const SectionTitle('Lặp lại'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Mỗi ngày'),
                selected: d.weekdays.length == 7,
                onSelected: (_) => ctl.update(
                  (x) => x.copyWith(weekdays: ScheduleRules.everyDay),
                ),
              ),
              ChoiceChip(
                label: const Text('Thứ 2 - Thứ 6'),
                selected:
                    d.weekdays.length == 5 &&
                    d.weekdays.containsAll(ScheduleRules.weekdaysOnly),
                onSelected: (_) => ctl.update(
                  (x) => x.copyWith(weekdays: ScheduleRules.weekdaysOnly),
                ),
              ),
            ],
          ),
          const Gap(10),
          // 7 days wrap onto more lines when text is large.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in ScheduleRules.dayNames.entries)
                FilterChip(
                  label: Text(e.value),
                  selected: d.weekdays.contains(e.key),
                  onSelected: (_) => ctl.toggleDay(e.key),
                ),
            ],
          ),
          const SectionTitle('Xem trước'),
          _Preview(d),
          const Gap(12),
          SettingRow(
            title: 'Nâng cao',
            subtitle:
                '${d.rules.repeatEveryMin == 0 ? 'Chỉ nhắc 1 lần' : 'Mỗi ${d.rules.repeatEveryMin} phút'} · Quá hạn sau ${d.rules.overdueAfterMin} phút',
            icon: AppIcon.sliders,
            onTap: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => const _AdvancedSheet(),
            ),
          ),
        ],
      ),
    );
  }
}

/// What the person will see. Display only: nothing is sent from here.
class _Preview extends StatelessWidget {
  const _Preview(this.d);
  final ScheduleDraft d;
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final question = d.kind == CheckKind.custom
        ? (d.customQuestion.trim().isEmpty
              ? 'Câu hỏi của bạn'
              : d.customQuestion.trim())
        : d.kind.question;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${ScheduleRules.hm(d.minutes)} · ${ScheduleRules.days(d.weekdays)}',
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const Gap(6),
          Text(question, style: Theme.of(context).textTheme.headlineMedium),
          const Gap(10),
          Container(
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: t.sage,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Text(
              d.kind == CheckKind.custom ? 'Xác nhận' : d.kind.action,
              style: TextStyle(color: t.accent, fontWeight: FontWeight.w600),
            ),
          ),
          const Gap(8),
          Text(
            'Chỉ xem trước, không gửi thật.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

/// Reminder, overdue and timezone. Changes apply to the draft at once; Save keeps them.
class _AdvancedSheet extends ConsumerWidget {
  const _AdvancedSheet();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(draftControllerProvider);
    final ctl = ref.read(draftControllerProvider.notifier);
    final r = d.rules;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Nâng cao', style: Theme.of(context).textTheme.headlineMedium),
            const Gap(12),
            Text(
              'Nhắc lại nếu chưa xác nhận',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const Gap(8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in ReminderRules.repeatOptions)
                  ChoiceChip(
                    label: Text(m == 0 ? 'Chỉ nhắc 1 lần' : 'Mỗi $m phút'),
                    selected: r.repeatEveryMin == m,
                    onSelected: (_) => ctl.update(
                      (x) => x.copyWith(rules: r.copyWith(repeatEveryMin: m)),
                    ),
                  ),
              ],
            ),
            const Gap(16),
            Text(
              'Báo quá hạn sau',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const Gap(8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in ReminderRules.overdueOptions)
                  ChoiceChip(
                    label: Text('$m phút'),
                    selected: r.overdueAfterMin == m,
                    onSelected: (_) => ctl.update(
                      (x) => x.copyWith(rules: r.copyWith(overdueAfterMin: m)),
                    ),
                  ),
              ],
            ),
            const Gap(16),
            ToggleRow(
              title: 'Báo cho quản trị viên khi quá hạn',
              value: r.notifyAdmins,
              onChanged: (v) => ctl.update(
                (x) => x.copyWith(rules: r.copyWith(notifyAdmins: v)),
              ),
            ),
            const Gap(12),
            // Spec F04: the time is the recipient's local time, stored with an IANA zone.
            Text(
              'Giờ theo múi giờ của người nhận (Asia/Ho_Chi_Minh). Việt Nam không đổi giờ mùa hè.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const Gap(16),
            AppButton(
              label: 'Xong',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

/// H06 Detail: pause, edit, delete (with undo).
class ScheduleDetailScreen extends ConsumerWidget {
  const ScheduleDetailScreen({
    required this.id,
    this.embedded = false,
    super.key,
  });
  final String id;

  /// Inside the right pane: no Back.
  final bool embedded;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list =
        ref.watch(schedulesControllerProvider).value ?? const <Schedule>[];
    final s = list.where((x) => x.id == id).firstOrNull;
    final ctl = ref.read(schedulesControllerProvider.notifier);
    if (s == null) {
      return const PageScaffold(
        title: 'Chi tiết lịch',
        children: [
          EmptyState(
            title: 'Không tìm thấy lịch',
            message: 'Lịch này đã được xóa.',
          ),
        ],
      );
    }
    return PageScaffold(
      title: 'Chi tiết lịch',
      showBack: !embedded,
      children: [
        AppCard(
          tint: const [Color(0xFFE4F0E4), Color(0xFFD3E7D6)],
          child: Row(
            children: [
              AppIconView(s.kind.icon, size: 36),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.question,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    Text('${s.timeLabel} · ${s.daysLabel}'),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Gap(),
        SettingRow(
          title: 'Người nhận',
          subtitle: _names(ref, s.memberIds),
          icon: AppIcon.users,
        ),
        const Gap(10),
        SettingRow(
          title: 'Nhắc lại',
          subtitle: s.rules.repeatEveryMin == 0
              ? 'Chỉ nhắc 1 lần'
              : 'Mỗi ${s.rules.repeatEveryMin} phút',
          icon: AppIcon.repeat,
        ),
        const Gap(10),
        SettingRow(
          title: 'Quá hạn sau',
          subtitle:
              '${s.rules.overdueAfterMin} phút${s.rules.notifyAdmins ? ' · báo quản trị viên' : ''}',
          icon: AppIcon.clock,
        ),
        const Gap(10),
        if (ref.watch(sessionProvider).role.canManageSchedules) ...[
          ToggleRow(
            title: 'Đang hoạt động',
            subtitle: s.active
                ? null
                : 'Tạm dừng: không nhắc, không tính quá hạn',
            value: s.active,
            onChanged: (v) => ctl.setActive(s.id, v),
          ),
          const Gap(10),
          _PauseSection(s),
          const Gap(16),
          AppButton(
            label: 'Chỉnh sửa',
            icon: AppIcon.edit,
            variant: AppButtonVariant.secondary,
            onPressed: () => context.push('/schedules/${s.id}/edit'),
          ),
          const Gap(),
          SettingRow(
            title: 'Xóa lịch',
            icon: AppIcon.trash,
            destructive: true,
            onTap: () async {
              final removed = await ctl.remove(s.id);
              if (!context.mounted || removed == null) return;
              popOr(context, '/schedules');
              toast(context, 'Đã xóa lịch', undo: () => ctl.restore(removed));
            },
          ),
        ] else
          const Text('Bạn chỉ có quyền xem lịch này.'),
      ],
    );
  }
}

String _pause(WidgetRef ref, Schedule s) {
  final p = s.pauseLabel(ref.read(clockProvider).now());
  return p == null ? '' : ' · $p';
}

/// F13: pause today, pause a week, skip the next one, or resume. All one tap, results show in place.
class _PauseSection extends ConsumerWidget {
  const _PauseSection(this.s);
  final Schedule s;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctl = ref.read(schedulesControllerProvider.notifier);
    final label = s.pauseLabel(ref.read(clockProvider).now());
    final paused = label != null;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tạm dừng', style: Theme.of(context).textTheme.titleMedium),
          if (paused) ...[
            const Gap(6),
            Text(label),
            const Gap(10),
            AppButton(
              label: 'Tiếp tục lịch',
              icon: AppIcon.repeat,
              variant: AppButtonVariant.secondary,
              onPressed: () => ctl.setActive(s.id, true),
            ),
          ] else ...[
            const Gap(10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  label: const Text('Hôm nay'),
                  onPressed: () => ctl.pauseDays(s.id, 1),
                ),
                ActionChip(
                  label: const Text('7 ngày'),
                  onPressed: () => ctl.pauseDays(s.id, 7),
                ),
                ActionChip(
                  label: const Text('Cuối tuần'),
                  onPressed: () {
                    final (a, b) = ScheduleRules.weekend(
                      ref.read(clockProvider).now(),
                    );
                    ctl.pauseRange(s.id, a, b);
                  },
                ),
                ActionChip(
                  label: const Text('Nghỉ hè'),
                  onPressed: () {
                    final (a, b) = ScheduleRules.summerBreak(
                      ref.read(clockProvider).now(),
                    );
                    ctl.pauseRange(s.id, a, b);
                  },
                ),
                ActionChip(
                  label: const Text('Chọn ngày…'),
                  onPressed: () async {
                    final now = ref.read(clockProvider).now();
                    final r = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(now.year, now.month, now.day),
                      lastDate: DateTime(now.year + 2, now.month, now.day),
                    );
                    if (r != null) await ctl.pauseRange(s.id, r.start, r.end);
                  },
                ),
                ActionChip(
                  label: const Text('Bỏ qua lần tới'),
                  onPressed: () => ctl.skipNext(s.id),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../family/presentation/family_controller.dart';
import '../domain/schedules.dart';

class SchedulesController extends AsyncNotifier<List<Schedule>> {
  SchedulesRepository get _repo => ref.read(schedulesRepositoryProvider);

  @override
  Future<List<Schedule>> build() async {
    final r = await _repo.all(ref.watch(selectedFamilyProvider));
    return r.fold((f) => throw f, (v) => v);
  }

  Schedule? byId(String id) =>
      state.value?.where((s) => s.id == id).firstOrNull;

  Future<void> _reload() async {
    ref.invalidateSelf();
    await future;
  }

  Future<void> save(Schedule s) async {
    await _repo.save(s);
    await _reload();
  }

  Future<void> _apply(String id, Schedule Function(Schedule) f) async {
    final s = byId(id);
    if (s == null) return;
    final next = f(s);
    state = AsyncData([for (final x in state.value!) x.id == id ? next : x]);
    await _repo.save(next);
  }

  /// One tap pause/resume, updates in place. Resuming clears date pauses and skip too.
  Future<void> setActive(String id, bool active) =>
      _apply(id, (s) => active ? s.resumed() : s.copyWith(active: false));

  /// Pause for [days] calendar days including today (1 = today only).
  Future<void> pauseDays(String id, int days) {
    final now = ref.read(clockProvider).now();
    final end = DateTime(now.year, now.month, now.day + days - 1);
    return _apply(id, (s) => s.copyWith(pausedUntil: end));
  }

  /// Pause a booked range (vacation, school holiday). [from] may be in the future.
  Future<void> pauseRange(String id, DateTime from, DateTime to) =>
      _apply(id, (s) => s.copyWith(pausedFrom: from, pausedUntil: to));

  Future<void> skipNext(String id) =>
      _apply(id, (s) => s.copyWith(skipNext: true));

  /// Deleted schedules can be restored with [restore] (undo).
  Future<Schedule?> remove(String id) async {
    final s = byId(id);
    if (s == null) return null;
    await _repo.delete(id);
    await _reload();
    return s;
  }

  Future<void> restore(Schedule s) => save(s);
}

final schedulesControllerProvider =
    AsyncNotifierProvider<SchedulesController, List<Schedule>>(
      SchedulesController.new,
    );

/// The wizard H02-H05 edits one draft. [editingId] is set when changing an existing schedule (from H06).
class ScheduleDraft {
  const ScheduleDraft({
    this.editingId = '',
    this.memberIds = const [],
    this.kind = CheckKind.health,
    this.customQuestion = '',
    this.minutes = 480,
    this.weekdays = ScheduleRules.everyDay,
    this.rules = const ReminderRules(),
  });
  final String editingId;
  final List<String> memberIds;
  final CheckKind kind;
  final String customQuestion;
  final int minutes;
  final Set<int> weekdays;
  final ReminderRules rules;

  ScheduleDraft copyWith({
    List<String>? memberIds,
    CheckKind? kind,
    String? customQuestion,
    int? minutes,
    Set<int>? weekdays,
    ReminderRules? rules,
  }) => ScheduleDraft(
    editingId: editingId,
    memberIds: memberIds ?? this.memberIds,
    kind: kind ?? this.kind,
    customQuestion: customQuestion ?? this.customQuestion,
    minutes: minutes ?? this.minutes,
    weekdays: weekdays ?? this.weekdays,
    rules: rules ?? this.rules,
  );

  /// Same content (ignores nothing): used to tell whether there are unsaved changes.
  bool sameAs(ScheduleDraft o) =>
      editingId == o.editingId &&
      kind == o.kind &&
      customQuestion.trim() == o.customQuestion.trim() &&
      minutes == o.minutes &&
      {...memberIds}.difference({...o.memberIds}).isEmpty &&
      memberIds.length == o.memberIds.length &&
      weekdays.length == o.weekdays.length &&
      weekdays.containsAll(o.weekdays) &&
      rules.repeatEveryMin == o.rules.repeatEveryMin &&
      rules.overdueAfterMin == o.rules.overdueAfterMin &&
      rules.notifyAdmins == o.rules.notifyAdmins;

  factory ScheduleDraft.from(Schedule s) => ScheduleDraft(
    editingId: s.id,
    memberIds: s.memberIds,
    kind: s.kind,
    customQuestion: s.customQuestion,
    minutes: s.minutes,
    weekdays: s.weekdays,
    rules: s.rules,
  );
}

class DraftController extends Notifier<ScheduleDraft> {
  @override
  ScheduleDraft build() => const ScheduleDraft();

  void start([Schedule? existing]) => state = existing == null
      ? const ScheduleDraft()
      : ScheduleDraft.from(existing);
  void update(ScheduleDraft Function(ScheduleDraft) f) => state = f(state);

  void toggleMember(String id) {
    final ids = [...state.memberIds];
    ids.contains(id) ? ids.remove(id) : ids.add(id);
    state = state.copyWith(memberIds: ids);
  }

  void toggleDay(int d) {
    final days = {...state.weekdays};
    days.contains(d) ? days.remove(d) : days.add(d);
    state = state.copyWith(weekdays: days);
  }

  Future<void> save() async {
    final d = state;
    final old = ref
        .read(schedulesControllerProvider.notifier)
        .byId(d.editingId);
    await ref
        .read(schedulesControllerProvider.notifier)
        .save(
          Schedule(
            pausedUntil: old?.pausedUntil,
            pausedFrom: old?.pausedFrom,
            skipNext: old?.skipNext ?? false,
            id: d.editingId,
            familyId: ref.read(selectedFamilyProvider),
            memberIds: d.memberIds,
            kind: d.kind,
            minutes: d.minutes,
            weekdays: d.weekdays,
            customQuestion: d.customQuestion.trim(),
            rules: d.rules,
            active: d.editingId.isEmpty
                ? true
                : (ref
                          .read(schedulesControllerProvider.notifier)
                          .byId(d.editingId)
                          ?.active ??
                      true),
          ),
        );
  }
}

final draftControllerProvider =
    NotifierProvider<DraftController, ScheduleDraft>(DraftController.new);

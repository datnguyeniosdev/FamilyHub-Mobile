import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../domain/family.dart';

/// D04: which family the whole app is looking at.
class SelectedFamily extends Notifier<String> {
  @override
  String build() => 'nguyen';
  void select(String id) => state = id;
}

final selectedFamilyProvider = NotifierProvider<SelectedFamily, String>(
  SelectedFamily.new,
);

final familiesProvider = FutureProvider<List<FamilyRef>>(
  (ref) async => (await ref.read(familyRepositoryProvider).families()).fold(
    (f) => throw f,
    (v) => v,
  ),
);

class FamilyController extends AsyncNotifier<FamilyOverview> {
  @override
  Future<FamilyOverview> build() async {
    final r = await ref
        .read(familyRepositoryProvider)
        .overview(ref.watch(selectedFamilyProvider));
    return r.fold(
      (f) => throw f,
      (o) => o.stamped(ref.read(clockProvider).now()),
    );
  }

  /// One tap, in place. Repeat taps are ignored while sending; failed can be retried with one tap.
  Future<void> remind(String memberId) async {
    final m = state.value?.member(memberId);
    if (m == null || m.reminder == ReminderState.sending) return;
    _update(m.copyWith(reminder: ReminderState.sending));
    ReminderState next;
    DateTime? at;
    try {
      final r = await ref.read(remindMemberProvider)(
        RemindParams(state.value!.id, memberId),
      );
      (next, at) = switch (r) {
        Ok(:final value) => (ReminderState.sent, value),
        Err() => (ReminderState.failed, null),
      };
    } on Object catch (e) {
      ref.read(loggerProvider).warn('remind crashed', e);
      (next, at) = (ReminderState.failed, null);
    }
    final cur = state.value?.member(memberId);
    if (cur != null) _update(cur.copyWith(reminder: next, remindedAt: at));
  }

  void _update(FamilyMember m) {
    final o = state.value;
    if (o != null) state = AsyncData(o.withMember(m));
  }
}

final familyControllerProvider =
    AsyncNotifierProvider<FamilyController, FamilyOverview>(
      FamilyController.new,
    );

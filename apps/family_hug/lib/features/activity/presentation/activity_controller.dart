import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../checkin/presentation/checkin_controller.dart';
import '../../family/presentation/family_controller.dart';
import '../../session/domain/session.dart';
import '../../session/session_controller.dart';
import '../../sos/presentation/sos_controller.dart';
import '../domain/activity.dart';

/// Every event of the selected family. Also records what *this* user does on Home (one-tap check-in, SOS)
/// so history stays consistent without those features knowing about it.
class ActivityController extends AsyncNotifier<List<ActivityEvent>> {
  ActivityRepository get _repo => ref.read(activityRepositoryProvider);

  @override
  Future<List<ActivityEvent>> build() async {
    final familyId = ref.watch(selectedFamilyProvider);
    ref.listen(sosControllerProvider, (prev, next) {
      if (prev?.button != EmergencyButtonState.sent &&
          next.button == EmergencyButtonState.sent) {
        _record(EventKind.sosSent);
      }
    });
    ref.listen(checkInControllerProvider('oc-demo'), (prev, next) {
      final was = prev?.value?.button;
      final now = next.value?.button;
      if (was != now && now == CheckInButtonState.confirmed) {
        _record(EventKind.confirmed);
      }
    });
    final r = await _repo.all(familyId);
    return r.fold((f) => throw f, (v) => v);
  }

  Future<void> _record(EventKind kind) async {
    final s = ref.read(sessionProvider);
    await _repo.add(
      ActivityEvent(
        id: '',
        familyId: ref.read(selectedFamilyProvider),
        memberId: s.userId,
        kind: kind,
        at: ref.read(clockProvider).now(),
        read: true,
      ),
    );
    ref.invalidateSelf();
  }

  /// F07: records an unscheduled self report. It is its own event and never confirms a schedule.
  Future<DateTime> recordQuick(String template) async {
    final s = ref.read(sessionProvider);
    final at = ref.read(clockProvider).now();
    await _repo.add(
      ActivityEvent(
        id: '',
        familyId: ref.read(selectedFamilyProvider),
        memberId: s.userId,
        kind: EventKind.quickConfirmed,
        at: at,
        read: true,
        note: template,
      ),
    );
    ref.invalidateSelf();
    return at;
  }

  ActivityEvent? byId(String id) =>
      state.value?.where((e) => e.id == id).firstOrNull;

  Future<void> markRead(String id) async {
    final e = byId(id);
    if (e == null || e.read) return;
    state = AsyncData([
      for (final x in state.value!) x.id == id ? x.copyWith(read: true) : x,
    ]);
    await _repo.markRead([id]);
  }

  Future<void> markAllRead() async {
    final list = state.value;
    if (list == null) return;
    state = AsyncData([for (final x in list) x.copyWith(read: true)]);
    await _repo.markRead([for (final x in list) x.id]);
  }

  /// J04: one tap, in place. Idempotent.
  Future<void> acknowledgeSos(String eventId) async {
    final me = ref.read(sessionProvider).userId;
    final r = await _repo.acknowledge(eventId, me);
    if (r.isOk) {
      ref.invalidateSelf();
      await future;
    }
  }
}

final activityControllerProvider =
    AsyncNotifierProvider<ActivityController, List<ActivityEvent>>(
      ActivityController.new,
    );

/// What the current user is allowed to see: admins everything, members their own events and every SOS.
final visibleActivityProvider = Provider<AsyncValue<List<ActivityEvent>>>((
  ref,
) {
  final s = ref.watch(sessionProvider);
  return ref
      .watch(activityControllerProvider)
      .whenData(
        (all) => s.role.seesFamily
            ? all
            : [
                for (final e in all)
                  if (e.memberId == s.userId || e.kind == EventKind.sosSent) e,
              ],
      );
});

final unreadCountProvider = Provider<int>(
  (ref) =>
      ref.watch(visibleActivityProvider).value?.where((e) => !e.read).length ??
      0,
);

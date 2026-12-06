import 'package:native_services/native_services.dart';

import '../checkin/presentation/checkin_controller.dart';
import '../family/domain/family.dart';
import '../schedules/domain/schedules.dart';
import '../watch/watch_state_builder.dart' show watchCheckInState;
import '../settings/domain/settings.dart';

/// Pure function: what the home-screen widgets (W01-W05) should show right now.
/// Widgets can be stale, so the snapshot always carries [WidgetSnapshot.updatedAt].
WidgetSnapshot buildWidgetSnapshot({
  required DateTime now,
  required CheckInUiState? checkIn,
  required FamilyOverview? family,
  required List<Schedule> schedules,
  required AppSettings settings,
  required bool isAdmin,
}) {
  // Next active schedule today at or after now (by minutes after midnight and weekday).
  final minutesNow = now.hour * 60 + now.minute;
  final today =
      schedules
          .where((s) => s.active && s.weekdays.contains(now.weekday))
          .toList()
        ..sort((a, b) => a.minutes.compareTo(b.minutes));
  final next =
      today.where((s) => s.minutes >= minutesNow).firstOrNull ??
      today.firstOrNull;
  final hide = settings.hideLockScreenContent;
  final o = checkIn?.occurrence;
  return WidgetSnapshot(
    updatedAt: now,
    occurrenceId: o?.id,
    checkInState: checkIn == null ? null : watchCheckInState(checkIn.button),
    dueLabel: o?.dueLabel,
    question: hide ? 'Đến giờ xác nhận' : o?.question,
    actionLabel: o?.actionLabel,
    confirmedAt: checkIn?.confirmedAt,
    // Only admins see the family overview; members get no counts.
    familyName: isAdmin ? family?.name : null,
    confirmedCount: isAdmin ? (family?.confirmed ?? 0) : 0,
    pendingCount: isAdmin ? (family?.pending ?? 0) : 0,
    overdueCount: isAdmin ? (family?.overdue ?? 0) : 0,
    nextTime: next?.timeLabel,
    nextQuestion: hide ? null : next?.question,
    callName: settings.primary?.name,
    callPhone: settings.primary?.phone,
    hideSensitive: hide,
  );
}

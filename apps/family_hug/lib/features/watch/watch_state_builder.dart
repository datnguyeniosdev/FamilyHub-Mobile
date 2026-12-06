import 'package:design_system/design_system.dart';

import '../../shared/tr.dart';
import '../checkin/presentation/checkin_controller.dart';
import '../family/domain/family.dart';
import '../schedules/domain/schedules.dart';
import '../settings/domain/settings.dart';

/// Protocol version shared with the watch apps (docs/watch-protocol.md).
const watchProtocolVersion = 1;

String _stateName(CheckInButtonState b) => switch (b) {
  CheckInButtonState.pending => 'pending',
  CheckInButtonState.submitting => 'sending',
  CheckInButtonState.confirmed => 'confirmed',
  CheckInButtonState.failed => 'failed',
  CheckInButtonState.queued => 'queued',
  CheckInButtonState.alreadyConfirmed => 'alreadyConfirmed',
  CheckInButtonState.expired => 'expired',
  CheckInButtonState.notDue => 'notDue',
};

/// Name used in watch replies for a finished check-in attempt.
String watchCheckInState(CheckInButtonState b) => _stateName(b);

/// Pure function: the state sent to the watch. Signed out => nothing personal at all (the watch wipes its cache).
Map<String, Object?> buildWatchState({
  required DateTime now,
  required bool signedIn,
  required bool seesFamily,
  required CheckInUiState? checkIn,
  required FamilyOverview? family,
  required List<Schedule> schedules,
  required AppSettings settings,
}) {
  if (!signedIn) {
    return {
      'v': watchProtocolVersion,
      'updatedAt': now.toUtc().toIso8601String(),
      'signedIn': false,
    };
  }
  final minutesNow = now.hour * 60 + now.minute;
  final today =
      schedules
          .where((s) => !s.isPaused(now) && s.weekdays.contains(now.weekday))
          .toList()
        ..sort((a, b) => a.minutes.compareTo(b.minutes));
  final next =
      today.where((s) => s.minutes >= minutesNow).firstOrNull ??
      today.firstOrNull;
  final o = checkIn?.occurrence;
  final primary = settings.primary;
  return {
    'v': watchProtocolVersion,
    'updatedAt': now.toUtc().toIso8601String(),
    'signedIn': true,
    'lang': settings.lang == AppLang.en ? 'en' : 'vi',
    'locked': settings.hideLockScreenContent,
    'seesFamily': seesFamily,
    'checkIn': o == null || checkIn == null
        ? null
        : {
            'occurrenceId': o.id,
            'question': o.question,
            'actionLabel': o.actionLabel,
            'state': _stateName(checkIn.button),
            'confirmedAt': checkIn.confirmedAt?.toUtc().toIso8601String(),
            'dueLabel': o.dueLabel,
          },
    // Only caregiver-side roles get family counts (check-ins, not people).
    'family': seesFamily && family != null
        ? {
            'name': family.name,
            'confirmed': family.confirmed,
            'pending': family.pending,
            'overdue': family.overdue,
            'total': family.total,
            // The most overdue person: the watch shows this one line (spec: glanceable).
            'worst': family.worst == null
                ? null
                : {
                    'name': family.worst!.name,
                    'overdueMinutes': family.worst!.overdueMinutes,
                  },
          }
        : null,
    'call': primary == null
        ? null
        : {'name': primary.name, 'phone': primary.phone},
    'next': next == null
        ? null
        : {'time': next.timeLabel, 'question': next.question},
  };
}

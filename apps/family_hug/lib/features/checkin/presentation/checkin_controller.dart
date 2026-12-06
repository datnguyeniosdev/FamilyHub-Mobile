import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../shared/page.dart';
import '../../../shared/strings.dart';
import '../../settings/presentation/settings_controller.dart';
import '../domain/confirm_occurrence.dart';
import '../domain/occurrence.dart';

class CheckInUiState {
  const CheckInUiState(this.occurrence, this.button, [this.confirmedAt]);
  final Occurrence occurrence;
  final CheckInButtonState button;
  final DateTime? confirmedAt;
  CheckInUiState with_(CheckInButtonState b, [DateTime? at]) =>
      CheckInUiState(occurrence, b, at ?? confirmedAt);

  /// Button text per state. Only a server-accepted confirmation may say "confirmed" (BR-04).
  String get label => switch (button) {
    CheckInButtonState.pending => occurrence.actionLabel,
    CheckInButtonState.submitting => S.sending,
    CheckInButtonState.confirmed ||
    CheckInButtonState.alreadyConfirmed => S.confirmedTitle,
    CheckInButtonState.queued => S.waiting,
    CheckInButtonState.failed => S.retry,
    CheckInButtonState.notDue => 'Chưa đến giờ',
    CheckInButtonState.expired => 'Không còn cần nữa',
  };

  String? get sublabel => switch (button) {
    CheckInButtonState.pending => S.tapOnce,
    CheckInButtonState.confirmed || CheckInButtonState.alreadyConfirmed =>
      confirmedAt == null ? null : 'lúc ${hm(confirmedAt!)}',
    CheckInButtonState.queued => S.waitingSub,
    CheckInButtonState.notDue =>
      occurrence.dueLabel == null ? null : 'Mở lúc ${occurrence.dueLabel}',
    _ => null,
  };
}

/// State machine of spec section 03: pending -> submitting -> confirmed / failed / queued.
class CheckInController extends AsyncNotifier<CheckInUiState> {
  CheckInController(this.occurrenceId);
  final String occurrenceId;

  @override
  Future<CheckInUiState> build() async {
    final r = await ref.read(checkInRepositoryProvider).fetch(occurrenceId);
    return r.fold(
      (f) => throw f,
      (o) => CheckInUiState(o, _initial(o), o.confirmedAt),
    );
  }

  static CheckInButtonState _initial(Occurrence o) => switch (o.status) {
    OccurrenceStatus.pending => CheckInButtonState.pending,
    OccurrenceStatus.confirmed => CheckInButtonState.alreadyConfirmed,
    OccurrenceStatus.expired ||
    OccurrenceStatus.cancelled => CheckInButtonState.expired,
    OccurrenceStatus.notDue => CheckInButtonState.notDue,
  };

  Future<void> confirm() async {
    final s = state.value;
    // Lock repeat taps: only pending/failed may start a submit.
    if (s == null ||
        (s.button != CheckInButtonState.pending &&
            s.button != CheckInButtonState.failed)) {
      return;
    }
    state = AsyncData(s.with_(CheckInButtonState.submitting));
    final Result<ConfirmOutcome> r;
    try {
      r = await ref.read(confirmOccurrenceProvider)(occurrenceId);
    } on Object catch (e) {
      // Never leave the button stuck on "sending": show failed so one more tap retries.
      ref.read(loggerProvider).warn('confirm crashed', e);
      state = AsyncData(s.with_(CheckInButtonState.failed));
      return;
    }
    state = AsyncData(switch (r) {
      Ok(value: Confirmed(:final at)) => s.with_(
        CheckInButtonState.confirmed,
        at,
      ),
      Ok(value: AlreadyConfirmed(:final at)) => s.with_(
        CheckInButtonState.alreadyConfirmed,
        at,
      ),
      Ok(value: Queued()) => s.with_(CheckInButtonState.queued),
      Ok(value: ExpiredOutcome()) => s.with_(CheckInButtonState.expired),
      Err() => s.with_(CheckInButtonState.failed),
    });
    if (state.value?.button == CheckInButtonState.confirmed) {
      ref.read(settingsControllerProvider.notifier).tapFeedback();
    }
  }
}

final checkInControllerProvider =
    AsyncNotifierProvider.family<CheckInController, CheckInUiState, String>(
      CheckInController.new,
    );

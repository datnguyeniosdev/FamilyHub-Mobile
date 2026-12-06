import 'dart:async';

import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../settings/presentation/settings_controller.dart';
import '../domain/sos_status.dart';

/// Wait before each automatic retry: Fibonacci seconds. Total ~11s, then the user is told to call directly.
/// A stale SOS is never sent silently later (spec F11): after the last retry we stop.
const sosFibonacciBackoff = [
  Duration(seconds: 1),
  Duration(seconds: 2),
  Duration(seconds: 3),
  Duration(seconds: 5),
];

/// Per attempt: no answer in this time counts as a network failure.
const sosAttemptTimeout = Duration(seconds: 5);

final sosBackoffProvider = Provider<List<Duration>>((_) => sosFibonacciBackoff);
final sosTimeoutProvider = Provider<Duration>((_) => sosAttemptTimeout);

class SosUiState {
  const SosUiState(
    this.button, [
    this.receivedAt,
    this.attempt = 1,
    this.requestId,
  ]);
  final EmergencyButtonState button;
  final DateTime? receivedAt;

  /// 1-based number of the attempt in progress (or the last one made).
  final int attempt;

  /// Server id of the request that was accepted (null before it was).
  final String? requestId;

  bool get retrying => button == EmergencyButtonState.sending && attempt > 1;
}

class SosController extends Notifier<SosUiState> {
  @override
  SosUiState build() => const SosUiState(EmergencyButtonState.ready);

  /// One tap. Taps while sending or backing off are debounced away so a panicked double tap
  /// cannot create two alerts. On failure it retries by itself after 1, 2, 3, 5 seconds.
  Future<void> send() async {
    if (state.button != EmergencyButtonState.ready &&
        state.button != EmergencyButtonState.failed) {
      return;
    }
    final backoff = ref.read(sosBackoffProvider);
    for (var attempt = 1; attempt <= backoff.length + 1; attempt++) {
      state = SosUiState(EmergencyButtonState.sending, null, attempt);
      final ok = await _once(attempt);
      if (ok) return;
      if (attempt > backoff.length) break;
      await Future<void>.delayed(backoff[attempt - 1]);
    }
    state = SosUiState(EmergencyButtonState.failed, null, backoff.length + 1);
  }

  Future<bool> _once(int attempt) async {
    try {
      final r = await ref
          .read(sendSosProvider)(const NoParams())
          .timeout(ref.read(sosTimeoutProvider));
      return r.fold((_) => false, (v) {
        state = SosUiState(
          EmergencyButtonState.sent,
          v.receivedAt,
          attempt,
          v.id,
        );
        ref.read(sosStatusProvider.notifier).track(v.id);
        ref.read(settingsControllerProvider.notifier).tapFeedback();
        return true;
      });
    } on Object {
      // Timeout or crash: same as a network failure. Never stay locked on "sending".
      return false;
    }
  }
}

final sosControllerProvider = NotifierProvider<SosController, SosUiState>(
  SosController.new,
);

/// The repository, when it can report how a request is going (server mode). Null for the offline demo adapter.
final sosStatusSourceProvider = Provider<SosStatusSource?>((ref) {
  final r = ref.watch(sosRepositoryProvider);
  return r is SosStatusSource ? r as SosStatusSource : null;
});

final sosStatusIntervalProvider = Provider<Duration>(
  (_) => const Duration(seconds: 10),
);

/// Follows one SOS request after it was accepted, updating the status line in place (no navigation): which attempt went out,
/// whether somebody acknowledged, or that nobody did. Stops once somebody acknowledged or the request closed, or after 30 minutes.
class SosStatusController extends Notifier<SosStatus?> {
  Timer? _timer;
  String? _id;
  int _ticks = 0;
  static const _maxTicks = 180;

  @override
  SosStatus? build() {
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  void track(String requestId) {
    if (ref.read(sosStatusSourceProvider) == null) return;
    _timer?.cancel();
    _id = requestId;
    _ticks = 0;
    state = null;
    unawaited(_poll());
    _timer = Timer.periodic(
      ref.read(sosStatusIntervalProvider),
      (_) => unawaited(_poll()),
    );
  }

  Future<void> _poll() async {
    final src = ref.read(sosStatusSourceProvider);
    final id = _id;
    if (src == null || id == null) return;
    _ticks++;
    final r = await src.status(id);
    if (_id != id) return; // a newer request is being tracked
    if (r case Ok(:final value)) {
      state = value;
      if (value.state != 'active')
        _timer
            ?.cancel(); // acknowledged / cancelled / resolved: nothing more to wait for
    }
    if (_ticks >= _maxTicks) _timer?.cancel();
  }
}

final sosStatusProvider = NotifierProvider<SosStatusController, SosStatus?>(
  SosStatusController.new,
);

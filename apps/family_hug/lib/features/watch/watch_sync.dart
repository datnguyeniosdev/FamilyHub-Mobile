import 'dart:async';
import 'dart:convert';

import 'package:design_system/design_system.dart'
    show CheckInButtonState, EmergencyButtonState;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watch_bridge/watch_bridge.dart';

import '../../app/providers.dart';
import '../checkin/presentation/checkin_controller.dart';
import '../family/presentation/family_controller.dart';
import '../schedules/presentation/schedules_controller.dart';
import '../session/domain/session.dart';
import '../session/session_controller.dart';
import '../settings/presentation/settings_controller.dart';
import '../sos/presentation/sos_controller.dart';
import 'watch_state_builder.dart';

/// Where the transport comes from. Tests override it with a fake; the app uses the platform channel.
final watchTransportProvider = Provider<WatchTransport>(
  (ref) => MethodChannelWatchTransport(),
);

/// Turn the watch link on or off (off in tests and on platforms without a watch).
final watchEnabledProvider = Provider<bool>(
  (ref) => const bool.fromEnvironment('FH_WATCH', defaultValue: true),
);

/// How long the phone may take to answer one request before the watch gives up (protocol: 10 s).
const watchReplyBudget = Duration(seconds: 8);

Map<String, Object?> _reply(
  bool ok, {
  String? state,
  DateTime? at,
  String? reason,
}) => {
  'v': watchProtocolVersion,
  'ok': ok,
  if (state != null) 'state': state,
  if (at != null) 'at': at.toUtc().toIso8601String(),
  if (reason != null) 'reason': reason,
};

/// Keeps the watch in step with the app (state out) and runs what the watch asks (requests in).
/// The phone owns every rule: the watch only asks. Failures never reach the UI.
final watchSyncProvider = Provider<void>((ref) {
  if (!ref.read(watchEnabledProvider)) return;
  final transport = ref.read(watchTransportProvider);
  final log = ref.read(loggerProvider);
  var pending = false;
  final seen = <String>[]; // requestIds already handled (de-duplicates retries)

  Future<void> push() async {
    if (pending) return;
    pending = true;
    await Future<void>.delayed(Duration.zero); // coalesce bursts into one write
    pending = false;
    final session = ref.read(sessionProvider);
    try {
      await transport.publishState(
        jsonEncode(
          buildWatchState(
            now: ref.read(clockProvider).now(),
            signedIn: session.signedIn,
            seesFamily: session.role.seesFamily,
            checkIn: ref.read(checkInControllerProvider('oc-demo')).value,
            family: ref.read(familyControllerProvider).value,
            schedules: ref.read(schedulesControllerProvider).value ?? const [],
            settings: ref.read(settingsControllerProvider),
          ),
        ),
      );
    } on Object catch (e) {
      log.warn('watch publish failed', e);
    }
  }

  Future<Map<String, Object?>> handle(Map<String, Object?> m) async {
    if (m['v'] != watchProtocolVersion) {
      return _reply(false, reason: 'unknown');
    }
    if (!ref.read(sessionProvider).signedIn) {
      return _reply(false, reason: 'signedOut');
    }
    final id = m['requestId'] as String? ?? '';
    switch (m['action']) {
      case 'checkin':
        // Retries carry the same requestId: answer from the current state, never confirm twice.
        final occ = m['occurrenceId'] as String? ?? '';
        if (occ.isEmpty) return _reply(false, reason: 'unknown');
        final dup = id.isNotEmpty && seen.contains(id);
        if (id.isNotEmpty && !dup) {
          seen.add(id);
          if (seen.length > 50) seen.removeAt(0);
        }
        final ctl = ref.read(checkInControllerProvider(occ).notifier);
        await ref.read(checkInControllerProvider(occ).future);
        if (!dup) await ctl.confirm();
        final s = ref.read(checkInControllerProvider(occ)).value;
        final b = s?.button;
        if (b == null) return _reply(false, reason: 'unknown');
        final ok =
            b == CheckInButtonState.confirmed ||
            b == CheckInButtonState.alreadyConfirmed ||
            b == CheckInButtonState.queued;
        return _reply(ok, state: watchCheckInState(b), at: s?.confirmedAt);
      case 'sos':
        // SOS is never queued or replayed: if it did not go through in time the watch says so.
        try {
          await ref
              .read(sosControllerProvider.notifier)
              .send()
              .timeout(watchReplyBudget);
        } on TimeoutException {
          return _reply(false, state: 'failed', reason: 'timeout');
        }
        final s = ref.read(sosControllerProvider);
        return s.button == EmergencyButtonState.sent
            ? _reply(true, state: 'sent', at: s.receivedAt)
            : _reply(false, state: 'failed', reason: 'network');
      case 'refresh':
        unawaited(push());
        return _reply(true);
      default:
        return _reply(false, reason: 'unknown');
    }
  }

  final sub = transport.requests.listen((r) async {
    Map<String, Object?> answer;
    try {
      final decoded = jsonDecode(r.json);
      answer = decoded is Map<String, Object?>
          ? await handle(decoded)
          : _reply(false, reason: 'unknown');
    } on Object catch (e) {
      log.warn('watch request failed', e);
      answer = _reply(false, reason: 'unknown');
    }
    if (r.id.isNotEmpty) {
      try {
        await transport.reply(r.id, jsonEncode(answer));
      } on Object catch (e) {
        log.warn('watch reply failed', e);
      }
    }
  });
  ref
    ..onDispose(sub.cancel)
    ..listen(checkInControllerProvider('oc-demo'), (_, _) => push())
    ..listen(familyControllerProvider, (_, _) => push())
    ..listen(schedulesControllerProvider, (_, _) => push())
    ..listen(settingsControllerProvider, (_, _) => push())
    ..listen(sessionProvider, (_, _) => push());
  push();
});

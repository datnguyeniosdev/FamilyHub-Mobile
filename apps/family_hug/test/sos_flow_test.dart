import 'dart:async';

import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:family_hug/app/providers.dart';
import 'package:family_hug/features/sos/domain/send_sos.dart';
import 'package:family_hug/features/sos/presentation/sos_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  sosRetryTests();
  test(
    'SOS is one tap: ready -> sending -> sent, repeat taps ignored while sending',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(c.dispose);
      final n = c.read(sosControllerProvider.notifier);
      final first = n.send();
      expect(
        c.read(sosControllerProvider).button,
        EmergencyButtonState.sending,
      );
      await n.send(); // ignored
      await first;
      expect(c.read(sosControllerProvider).button, EmergencyButtonState.sent);
      expect(c.read(sosControllerProvider).receivedAt, isNotNull);
    },
  );
}

class _FlakyRepo implements SosRepository {
  _FlakyRepo(this.failures, {this.hang = false});
  int failures;
  final bool hang;
  int calls = 0;
  @override
  Future<Result<SosReceipt>> send() async {
    calls++;
    if (hang) return Completer<Result<SosReceipt>>().future; // never answers
    if (failures-- > 0) return const Err(NetworkFailure());
    return Ok(SosReceipt('s', DateTime(2026, 12, 4, 9)));
  }
}

Future<(ProviderContainer, _FlakyRepo)> _flaky(
  int failures, {
  bool hang = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final repo = _FlakyRepo(failures, hang: hang);
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      sosRepositoryProvider.overrideWithValue(repo),
      sosBackoffProvider.overrideWithValue(
        List.filled(sosFibonacciBackoff.length, Duration.zero),
      ),
      sosTimeoutProvider.overrideWithValue(const Duration(milliseconds: 20)),
    ],
  );
  addTearDown(c.dispose);
  return (c, repo);
}

void sosRetryTests() {
  test('backoff delays are Fibonacci seconds', () {
    expect(sosFibonacciBackoff.map((d) => d.inSeconds), [1, 2, 3, 5]);
  });

  test('a failed send retries by itself and then succeeds', () async {
    final (c, repo) = await _flaky(2);
    await c.read(sosControllerProvider.notifier).send();
    expect(c.read(sosControllerProvider).button, EmergencyButtonState.sent);
    expect(repo.calls, 3);
  });

  test('no answer within the timeout counts as failure, then stops', () async {
    final (c, repo) = await _flaky(0, hang: true);
    await c.read(sosControllerProvider.notifier).send();
    expect(c.read(sosControllerProvider).button, EmergencyButtonState.failed);
    expect(repo.calls, sosFibonacciBackoff.length + 1); // never retries forever
  });

  test('after failing, one more tap starts a fresh round', () async {
    final (c, repo) = await _flaky(5);
    final n = c.read(sosControllerProvider.notifier);
    await n.send();
    expect(c.read(sosControllerProvider).button, EmergencyButtonState.failed);
    await n.send();
    expect(c.read(sosControllerProvider).button, EmergencyButtonState.sent);
    expect(repo.calls, 6);
  });
}

import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:family_hug/app/providers.dart';
import 'package:family_hug/features/checkin/data/in_memory_checkin_repository.dart';
import 'package:family_hug/features/checkin/domain/ports.dart';
import 'package:family_hug/features/checkin/presentation/checkin_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemOutbox implements ConfirmationOutbox {
  final ids = <String>[];
  @override
  Future<void> add(String id) async => ids.add(id);
  @override
  Future<List<String>> all() async => List.of(ids);
  @override
  Future<void> remove(String id) async => ids.remove(id);
}

class _CountingRepo extends InMemoryCheckInRepository {
  _CountingRepo(super.clock) : super(latency: Duration.zero);
  int confirms = 0;
  @override
  Future<Result<DateTime>> confirm(String id) {
    confirms++;
    return super.confirm(id);
  }
}

ProviderContainer _container(_CountingRepo repo, _MemOutbox outbox) =>
    ProviderContainer(
      overrides: [
        checkInRepositoryProvider.overrideWithValue(repo),
        outboxProvider.overrideWithValue(outbox),
        sharedPreferencesProvider.overrideWithValue(_prefs),
      ],
    );

late SharedPreferences _prefs;

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    _prefs = await SharedPreferences.getInstance();
  });

  test('one tap confirms with server time and locks repeat taps', () async {
    final repo = _CountingRepo(const SystemClock());
    final c = _container(repo, _MemOutbox());
    addTearDown(c.dispose);
    final p = checkInControllerProvider('oc-demo');
    await c.read(p.future);
    final n = c.read(p.notifier);
    // Two rapid taps: only the first may reach the server.
    await Future.wait([n.confirm(), n.confirm()]);
    expect(c.read(p).value!.button, CheckInButtonState.confirmed);
    expect(repo.confirms, 1);
    expect(c.read(p).value!.confirmedAt, isNotNull);
  });

  test(
    'offline keeps the same id in the outbox and never shows success',
    () async {
      final repo = _CountingRepo(const SystemClock())..offline = true;
      final outbox = _MemOutbox();
      final c = _container(repo, outbox);
      addTearDown(c.dispose);
      final p = checkInControllerProvider('oc-demo');
      await c.read(p.future);
      await c.read(p.notifier).confirm();
      expect(c.read(p).value!.button, CheckInButtonState.queued);
      expect(outbox.ids, ['oc-demo']);
    },
  );

  test('already confirmed occurrence does not send again', () async {
    final repo = _CountingRepo(const SystemClock());
    final c = _container(repo, _MemOutbox());
    addTearDown(c.dispose);
    await repo.confirm('oc-demo');
    repo.confirms = 0;
    final p = checkInControllerProvider('oc-demo');
    await c.read(p.future);
    expect(c.read(p).value!.button, CheckInButtonState.alreadyConfirmed);
    await c.read(p.notifier).confirm();
    expect(repo.confirms, 0);
  });
}

import 'package:design_system/design_system.dart';
import 'package:core/core.dart';

import '../domain/occurrence.dart';
import '../domain/ports.dart';

/// Development adapter. Replace with the HTTP repository once the backend contract is approved.
class InMemoryCheckInRepository implements CheckInRepository {
  InMemoryCheckInRepository(
    this._clock, {
    this.latency = const Duration(milliseconds: 700),
  });
  final Clock _clock;
  final Duration latency;
  bool offline = false;
  final _store = <String, Occurrence>{
    'oc-demo': const Occurrence(
      id: 'oc-demo',
      question: 'Hôm nay bà có khỏe không?',
      actionLabel: 'Tôi vẫn khỏe',
      recipients: ['Mẹ Hà', 'Bố Minh'],
      status: OccurrenceStatus.pending,
    ),
    // Demo states for the focused screen (spec F06): not yet due, old, already done.
    'oc-early': const Occurrence(
      id: 'oc-early',
      question: 'Con đã đến trường chưa?',
      actionLabel: 'Đã đến trường',
      recipients: ['Mẹ Hà'],
      status: OccurrenceStatus.notDue,
      dueLabel: '13:00',
      icon: AppIcon.school,
    ),
    'oc-old': const Occurrence(
      id: 'oc-old',
      question: 'Bạn đã uống thuốc chưa?',
      actionLabel: 'Đã uống thuốc',
      recipients: ['Mẹ Hà'],
      status: OccurrenceStatus.expired,
      icon: AppIcon.pill,
    ),
    'oc-done': Occurrence(
      id: 'oc-done',
      question: 'Bạn đã ăn cơm chưa?',
      actionLabel: 'Đã ăn cơm',
      recipients: const ['Mẹ Hà'],
      status: OccurrenceStatus.confirmed,
      confirmedAt: DateTime(2026, 12, 4, 12, 5),
      icon: AppIcon.utensils,
    ),
  };

  @override
  Future<Result<Occurrence>> fetch(String id) async {
    await Future<void>.delayed(latency);
    final o = _store[id];
    return o == null ? const Err(NotFoundFailure()) : Ok(o);
  }

  @override
  Future<Result<DateTime>> confirm(String id) async {
    await Future<void>.delayed(latency);
    if (offline) return const Err(NetworkFailure());
    final o = _store[id];
    if (o == null) return const Err(NotFoundFailure());
    if (o.status == OccurrenceStatus.notDue) {
      return const Err(ValidationFailure('not_due'));
    }
    if (o.status == OccurrenceStatus.expired ||
        o.status == OccurrenceStatus.cancelled) {
      return const Err(ExpiredFailure());
    }
    if (o.status == OccurrenceStatus.confirmed) {
      return Ok(o.confirmedAt!); // idempotent
    }
    final at = _clock.now();
    _store[id] = Occurrence(
      id: o.id,
      question: o.question,
      actionLabel: o.actionLabel,
      recipients: o.recipients,
      status: OccurrenceStatus.confirmed,
      confirmedAt: at,
      icon: o.icon,
    );
    return Ok(at);
  }
}

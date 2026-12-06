import 'package:core/core.dart';

import '../domain/activity.dart';

class InMemoryActivityRepository implements ActivityRepository {
  InMemoryActivityRepository(
    this._clock, {
    this.latency = const Duration(milliseconds: 200),
  }) {
    final now = _clock.now();
    DateTime at(int daysAgo, int h, int m) =>
        DateTime(now.year, now.month, now.day - daysAgo, h, m);
    for (final e in [
      ActivityEvent(
        id: 'e1',
        familyId: 'nguyen',
        memberId: 'ba',
        kind: EventKind.sosSent,
        at: at(1, 21, 12),
        read: true,
        acks: [Ack('me', at(1, 21, 13))],
      ),
      ActivityEvent(
        id: 'e2',
        familyId: 'nguyen',
        memberId: 'ba',
        kind: EventKind.confirmed,
        at: at(0, 8, 5),
      ),
      ActivityEvent(
        id: 'e3',
        familyId: 'nguyen',
        memberId: 'ong',
        kind: EventKind.confirmed,
        at: at(0, 8, 10),
      ),
      ActivityEvent(
        id: 'e4',
        familyId: 'nguyen',
        memberId: 'kid',
        kind: EventKind.reminderSent,
        at: at(0, 7, 30),
        read: true,
      ),
      ActivityEvent(
        id: 'e5',
        familyId: 'nguyen',
        memberId: 'kid',
        kind: EventKind.overdue,
        at: at(0, 8, 0),
      ),
      ActivityEvent(
        id: 'e6',
        familyId: 'nguyen',
        memberId: 'teen',
        kind: EventKind.joined,
        at: at(1, 18, 40),
        read: true,
      ),
      ActivityEvent(
        id: 'e7',
        familyId: 'ngoai',
        memberId: 'cu',
        kind: EventKind.confirmed,
        at: at(0, 8, 0),
      ),
    ]) {
      _items[e.id] = e;
    }
  }

  final Clock _clock;
  final Duration latency;
  final _items = <String, ActivityEvent>{};
  var _n = 0;

  @override
  Future<Result<List<ActivityEvent>>> all(String familyId) async {
    await Future<void>.delayed(latency);
    return Ok(
      _items.values.where((e) => e.familyId == familyId).toList()
        ..sort((a, b) => b.at.compareTo(a.at)),
    );
  }

  @override
  Future<Result<ActivityEvent>> add(ActivityEvent e) async {
    final saved = ActivityEvent(
      id: 'n${++_n}',
      familyId: e.familyId,
      memberId: e.memberId,
      kind: e.kind,
      at: e.at,
      read: e.read,
      acks: e.acks,
      refId: e.refId,
      note: e.note,
    );
    _items[saved.id] = saved;
    return Ok(saved);
  }

  @override
  Future<Result<void>> markRead(List<String> ids) async {
    for (final id in ids) {
      final e = _items[id];
      if (e != null) _items[id] = e.copyWith(read: true);
    }
    return const Ok(null);
  }

  @override
  Future<Result<ActivityEvent>> acknowledge(
    String eventId,
    String memberId,
  ) async {
    final e = _items[eventId];
    if (e == null) return const Err(NotFoundFailure());
    if (e.acks.any((a) => a.memberId == memberId)) return Ok(e); // idempotent
    return Ok(
      _items[eventId] = e.copyWith(
        read: true,
        acks: [...e.acks, Ack(memberId, _clock.now())],
      ),
    );
  }
}

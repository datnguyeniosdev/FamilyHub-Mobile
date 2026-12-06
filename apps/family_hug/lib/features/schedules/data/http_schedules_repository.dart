import 'package:core/core.dart';

import '../../../shared/api/api_client.dart';
import '../../../shared/api/family_resolver.dart';
import '../../../shared/api/server_kinds.dart';
import '../domain/schedules.dart';

/// Schedules <-> server routines. Differences, on purpose and visible:
/// - A server routine has ONE member. Saving a new schedule for several people creates one routine per person; they come back
///   as separate schedules (the first one is returned from `save`).
/// - The server sends one overdue alert (no `repeatEveryMin` repeats) and always to organizers/caregivers, so those two rules are
///   not stored. `overdueAfterMin` is the routine's grace period.
/// - Pausing: "until a date" and "stop" map to pause/resume/enabled. A booked-ahead pause (`pausedFrom` in the future) and
///   `skipNext` have no server support yet and are not sent.
/// - Timezone: new routines use the member's timezone (server default).
class HttpSchedulesRepository implements SchedulesRepository {
  HttpSchedulesRepository(this._api, this._family, this._clock);
  final ApiClient _api;
  final FamilyResolver _family;
  final Clock _clock;

  @override
  Future<Result<List<Schedule>>> all(String familyId) => guard(() async {
    final fid = await _family.resolve(familyId);
    final j = (await _api.get('/families/$fid/routines'))!;
    return [
      for (final r in (j['routines'] as List).cast<Map<String, dynamic>>())
        _toSchedule(r),
    ];
  });

  @override
  Future<Result<Schedule>> save(Schedule s) => guard(() async {
    if (s.id.isEmpty) {
      final fid = await _family.resolve(s.familyId);
      Map<String, dynamic>? first;
      for (final m in s.memberIds) {
        final r = (await _api.post(
          '/families/$fid/routines',
          body: _body(s, member: m),
        ))!;
        first ??= r;
        if (!s.active)
          await _api.request(
            'PATCH',
            '/routines/${r['id']}',
            body: {'enabled': false},
          );
      }
      return _toSchedule(first!);
    }
    var r = (await _api.request(
      'PATCH',
      '/routines/${s.id}',
      body: {..._body(s), 'enabled': s.active},
    ))!;
    final now = _clock.now();
    final from = s.pausedFrom;
    final until = s.pausedUntil;
    if (s.active && until != null && (from == null || !from.isAfter(now))) {
      final end = DateTime(
        until.year,
        until.month,
        until.day + 1,
      ); // paused through the end of that day
      final cur = r['paused_until'] == null
          ? null
          : DateTime.parse(r['paused_until'] as String);
      if (r['paused'] != true ||
          cur == null ||
          cur.difference(end).inMinutes.abs() > 1) {
        if (r['paused'] == true) await _api.post('/routines/${s.id}/resume');
        await _api.post(
          '/routines/${s.id}/pause',
          body: {'until': end.toUtc().toIso8601String()},
        );
      }
    } else if (s.active && until == null && r['paused'] == true) {
      await _api.post('/routines/${s.id}/resume');
    }
    r = (await _api.get('/routines/${s.id}'))!;
    return _toSchedule(r);
  });

  @override
  Future<Result<void>> delete(String id) => guard(() async {
    await _api.request('DELETE', '/routines/$id');
  });

  Map<String, dynamic> _body(Schedule s, {String? member}) {
    final hh = (s.minutes ~/ 60).toString().padLeft(2, '0');
    final mm = (s.minutes % 60).toString().padLeft(2, '0');
    return {
      if (member != null) 'member_id': member,
      if (member != null) 'type': serverTypeForKind(s.kind),
      'local_time': '$hh:$mm',
      'repeat_days': (s.weekdays.toList()..sort()),
      'grace_minutes': s.rules.overdueAfterMin,
      if (s.kind == CheckKind.custom) 'title': s.customQuestion,
    };
  }

  Schedule _toSchedule(Map<String, dynamic> r) {
    final t = (r['local_time'] as String).split(':');
    final paused = r['paused'] == true;
    final until = r['paused_until'] == null
        ? null
        : DateTime.parse(r['paused_until'] as String).toLocal();
    return Schedule(
      id: r['id'] as String,
      familyId: r['family_id'] as String,
      memberIds: [r['member_id'] as String],
      kind: kindForServerType(r['type'] as String),
      minutes: int.parse(t[0]) * 60 + int.parse(t[1]),
      weekdays: {for (final d in (r['repeat_days'] as List)) d as int},
      customQuestion: (r['title'] as String?) ?? '',
      rules: ReminderRules(
        repeatEveryMin: 0,
        overdueAfterMin: r['grace_minutes'] as int,
      ),
      // open-ended pause has no date in the app model: show it as stopped
      active: (r['enabled'] as bool) && !(paused && until == null),
      pausedUntil: paused && until != null
          ? DateTime(
              until.year,
              until.month,
              until.day,
            ).subtract(const Duration(days: 1))
          : null,
    );
  }
}

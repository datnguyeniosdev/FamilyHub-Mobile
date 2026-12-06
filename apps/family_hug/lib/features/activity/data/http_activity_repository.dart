import 'package:core/core.dart';

import '../../../shared/api/api_client.dart';
import '../../../shared/api/family_resolver.dart';
import '../domain/activity.dart';

/// Family event feed from the server (derived from check-ins, overdue events, assistance requests and pairings).
/// Events are created by the server, so [add] is a no-op acknowledgement. Read marks are per signed-in account.
class HttpActivityRepository implements ActivityRepository {
  HttpActivityRepository(this._api, this._family);
  final ApiClient _api;
  final FamilyResolver _family;
  String? _fid;

  @override
  Future<Result<List<ActivityEvent>>> all(String familyId) => guard(() async {
    final fid = _fid = await _family.resolve(familyId);
    final j = (await _api.get('/families/$fid/events?limit=200'))!;
    return [
      for (final e in (j['events'] as List).cast<Map<String, dynamic>>())
        _event(e, fid),
    ];
  });

  @override
  Future<Result<ActivityEvent>> add(ActivityEvent e) async => Ok(e);

  @override
  Future<Result<void>> markRead(List<String> ids) => guard(() async {
    final fid = _fid;
    if (fid == null || ids.isEmpty) return;
    await _api.post('/families/$fid/events/read', body: {'ids': ids});
  });

  /// [eventId] is an SOS event id ("sos:<request id>"). The signed-in adult is the one who acknowledges.
  @override
  Future<Result<ActivityEvent>> acknowledge(String eventId, String memberId) =>
      guard(() async {
        final fid = _fid!;
        await _api.post(
          '/emergency/requests/${eventId.replaceFirst('sos:', '')}/acknowledge',
        );
        final j = (await _api.get('/families/$fid/events?limit=200'))!;
        final list = (j['events'] as List).cast<Map<String, dynamic>>();
        return _event(list.firstWhere((e) => e['id'] == eventId), fid);
      });

  ActivityEvent _event(Map<String, dynamic> e, String fid) => ActivityEvent(
    id: e['id'] as String,
    familyId: fid,
    memberId: e['member_id'] as String,
    kind: switch (e['kind'] as String) {
      'overdue' => EventKind.overdue,
      'sosSent' => EventKind.sosSent,
      'sosAcknowledged' => EventKind.sosAcknowledged,
      'joined' => EventKind.joined,
      _ => EventKind.confirmed,
    },
    at: DateTime.parse(e['at'] as String).toLocal(),
    read: e['read'] as bool,
    refId: e['ref_id'] as String?,
    note: e['note'] as String?,
    acks: [
      for (final a in (e['acks'] as List).cast<Map<String, dynamic>>())
        Ack(
          a['account_id'] as String,
          DateTime.parse(a['at'] as String).toLocal(),
        ),
    ],
  );
}

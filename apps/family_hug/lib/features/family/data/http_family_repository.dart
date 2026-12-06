import 'package:core/core.dart';

import '../../../shared/api/api_client.dart';
import '../../../shared/api/family_resolver.dart';
import '../../../shared/api/server_kinds.dart';
import '../domain/family.dart';

/// Caregiver dashboard against the server: families, overview (per-member status) and "Nhắc" (remind).
class HttpFamilyRepository implements FamilyRepository {
  HttpFamilyRepository(this._api, this._clock, this._family);
  final ApiClient _api;
  final FamilyResolver _family;
  final Clock _clock;

  @override
  Future<Result<List<FamilyRef>>> families() => guard(() async {
    final j = (await _api.get('/families'))!;
    final out = <FamilyRef>[];
    for (final f in (j['families'] as List).cast<Map<String, dynamic>>()) {
      final m = (await _api.get('/families/${f['id']}/members'))!;
      out.add(
        FamilyRef(
          f['id'] as String,
          f['name'] as String,
          _roleLabel(f['role'] as String),
          (m['members'] as List).length,
        ),
      );
    }
    return out;
  });

  @override
  Future<Result<FamilyOverview>> overview(String selected) => guard(() async {
    final familyId = await _family.resolve(selected);
    final fam = (await _api.get('/families/$familyId'))!;
    final ov = (await _api.get('/families/$familyId/overview'))!;
    final sos = (await _api.get('/emergency/requests'))!;
    final now = _clock.now();
    final sosToday = (sos['requests'] as List)
        .cast<Map<String, dynamic>>()
        .where((r) {
          final at = DateTime.parse(r['created_at'] as String).toLocal();
          return r['family_id'] == familyId &&
              at.year == now.year &&
              at.month == now.month &&
              at.day == now.day;
        })
        .length;
    return FamilyOverview(
      id: familyId,
      name: fam['name'] as String,
      sosToday: sosToday,
      updatedAt: now,
      members: [
        for (final m in (ov['members'] as List).cast<Map<String, dynamic>>())
          _member(m, now),
      ],
    );
  });

  @override
  Future<Result<DateTime>> remind(String selected, String memberId) =>
      guard(() async {
        final familyId = await _family.resolve(selected);
        final r = (await _api.post(
          '/families/$familyId/members/$memberId/remind',
        ))!;
        return DateTime.parse(r['sent_at'] as String).toLocal();
      });

  FamilyMember _member(Map<String, dynamic> m, DateTime now) {
    final overdue = (m['overdue'] as List).cast<Map<String, dynamic>>();
    final next = m['next'] as Map<String, dynamic>?;
    final last = m['last_checkin_at'] == null
        ? null
        : DateTime.parse(m['last_checkin_at'] as String).toLocal();
    final doneToday =
        last != null &&
        last.year == now.year &&
        last.month == now.month &&
        last.day == now.day;
    final focus = overdue.isNotEmpty ? overdue.first : next;
    final status = overdue.isNotEmpty
        ? MemberStatus.overdue
        : (next != null && next['state'] == 'pending')
        ? MemberStatus.pending
        : doneToday
        ? MemberStatus.confirmed
        : MemberStatus.pending;
    final kind = focus == null
        ? null
        : kindForServerType(focus['type'] as String);
    final title = focus?['title'] as String?;
    final due = overdue.isEmpty
        ? null
        : DateTime.parse(overdue.first['due_at'] as String).toLocal();
    final shown = focus == null
        ? null
        : DateTime.parse(focus['scheduled_at'] as String).toLocal();
    return FamilyMember(
      id: m['member_id'] as String,
      name: m['display_name'] as String,
      question: kind == null
          ? ''
          : (title != null && title.isNotEmpty ? title : kind.question),
      timeLabel: shown == null
          ? ''
          : '${shown.hour.toString().padLeft(2, '0')}:${shown.minute.toString().padLeft(2, '0')}',
      status: status,
      phone: (m['phone'] as String?) ?? '',
      confirmedAt: last,
      overdueMinutes: due == null
          ? 0
          : now.difference(due).inMinutes.clamp(0, 100000),
    );
  }

  String _roleLabel(String role) => switch (role) {
    'organizer' => 'Chủ nhóm',
    'caregiver' => 'Người chăm sóc',
    _ => 'Người xem',
  };
}

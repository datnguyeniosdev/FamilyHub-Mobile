import 'package:core/core.dart';

import '../../../shared/roster.dart';
import '../domain/family.dart';

/// Demo data until the backend exists. Swap in providers.dart.
/// Who is in a family comes from the [Roster]; today's confirmation status is demo data.
class InMemoryFamilyRepository implements FamilyRepository {
  InMemoryFamilyRepository(
    this._clock,
    this._roster, {
    this.latency = const Duration(milliseconds: 400),
  });
  final Clock _clock;
  final Roster _roster;
  final Duration latency;

  static const _names = {'nguyen': 'Gia đình Nguyễn', 'ngoai': 'Nhà ngoại'};
  static const _roles = {'nguyen': 'Admin', 'ngoai': 'Member'};

  /// id -> (question, time, status). Anyone without a schedule yet shows as pending.
  static const _today = {
    'ba': ('Hôm nay có khỏe không?', '08:05', MemberStatus.confirmed),
    'kid': ('Con đã đến trường chưa?', '07:30', MemberStatus.overdue),
    'me': ('Bạn đã uống thuốc chưa?', '12:00', MemberStatus.pending),
    'teen': ('Bạn đã về nhà chưa?', '17:30', MemberStatus.overdue),
    'ong': ('Hôm nay có khỏe không?', '08:10', MemberStatus.confirmed),
    'cu': ('Hôm nay có khỏe không?', '08:00', MemberStatus.confirmed),
  };

  /// Demo: how long the overdue ones are overdue, in minutes.
  static const _lateBy = {'kid': 130, 'teen': 45};

  final _reminded = <String, DateTime>{};

  @override
  Future<Result<List<FamilyRef>>> families() async => Ok([
    for (final e in _names.entries)
      FamilyRef(e.key, e.value, _roles[e.key]!, _roster.of(e.key).length),
  ]);

  @override
  Future<Result<FamilyOverview>> overview(String familyId) async {
    await Future<void>.delayed(latency);
    final name = _names[familyId];
    if (name == null) return const Err(NotFoundFailure());
    return Ok(
      FamilyOverview(
        id: familyId,
        name: name,
        sosToday: 0,
        members: [
          for (final e in _roster.of(familyId))
            FamilyMember(
              id: e.id,
              name: e.name,
              question: _today[e.id]?.$1 ?? 'Chưa có lịch xác nhận',
              timeLabel: _today[e.id]?.$2 ?? '--:--',
              status: _today[e.id]?.$3 ?? MemberStatus.pending,
              phone: e.phone,
              remindedAt: _reminded[e.id],
              overdueMinutes: _lateBy[e.id] ?? 0,
            ),
        ],
      ),
    );
  }

  @override
  Future<Result<DateTime>> remind(String familyId, String memberId) async {
    await Future<void>.delayed(latency);
    if (_roster.byId(memberId) == null) return const Err(NotFoundFailure());
    return Ok(_reminded[memberId] = _clock.now());
  }
}

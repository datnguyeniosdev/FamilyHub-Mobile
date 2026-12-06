import 'package:core/core.dart';
import 'package:design_system/design_system.dart';

import '../../../shared/roster.dart';
import '../../session/domain/session.dart';
import '../domain/members.dart';

class InMemoryMembersRepository implements MembersRepository {
  InMemoryMembersRepository(
    this._roster, {
    this.latency = const Duration(milliseconds: 250),
  });
  final Roster _roster;
  final Duration latency;
  var _n = 0;

  // Per-person settings live here; identity (name, phone) lives in the roster.
  final _settings = <String, Member>{
    'me': const Member(
      id: 'me',
      name: 'Mẹ Hà',
      phone: '0901234569',
      role: UserRole.admin,
      mode: AppThemeMode.standard,
    ),
    'ong': const Member(
      id: 'ong',
      name: 'Ông Hải',
      phone: '0901234571',
      role: UserRole.admin,
      mode: AppThemeMode.senior,
    ),
    'ba': const Member(
      id: 'ba',
      name: 'Bà Lan',
      phone: '0901234567',
      role: UserRole.member,
      mode: AppThemeMode.senior,
    ),
    'kid': const Member(
      id: 'kid',
      name: 'Bé Bin',
      phone: '0901234568',
      role: UserRole.member,
      mode: AppThemeMode.kids,
    ),
    'teen': const Member(
      id: 'teen',
      name: 'Khoa',
      phone: '0901234570',
      role: UserRole.member,
      mode: AppThemeMode.standard,
    ),
    'cu': const Member(
      id: 'cu',
      name: 'Cụ Mai',
      phone: '0901234572',
      role: UserRole.admin,
      mode: AppThemeMode.senior,
    ),
  };

  Member _of(RosterEntry e) =>
      (_settings[e.id] ??
      Member(
        id: e.id,
        name: e.name,
        phone: e.phone,
        role: UserRole.member,
        mode: AppThemeMode.standard,
      ));

  @override
  Future<Result<List<Member>>> all(String familyId) async {
    await Future<void>.delayed(latency);
    return Ok([for (final e in _roster.of(familyId)) _of(e)]);
  }

  @override
  Future<Result<Member>> save(Member m) async {
    if (_roster.byId(m.id) == null) return const Err(NotFoundFailure());
    return Ok(_settings[m.id] = m);
  }

  @override
  Future<Result<Member>> add(
    String familyId, {
    required String name,
    required String phone,
    required UserRole role,
    required AppThemeMode mode,
  }) async {
    await Future<void>.delayed(latency);
    final id = 'm${++_n}';
    _roster.add(
      RosterEntry(
        id: id,
        familyId: familyId,
        name: name.trim(),
        phone: phone.trim(),
      ),
    );
    return Ok(
      _settings[id] = Member(
        id: id,
        name: name.trim(),
        phone: phone.trim(),
        role: role,
        mode: mode,
      ),
    );
  }

  @override
  Future<Result<void>> remove(String id) async {
    _roster.remove(id);
    _settings.remove(id);
    return const Ok(null);
  }
}

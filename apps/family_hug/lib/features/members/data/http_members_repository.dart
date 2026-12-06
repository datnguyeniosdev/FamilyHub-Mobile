import 'package:core/core.dart';
import 'package:design_system/design_system.dart';

import '../../../shared/api/api_client.dart';
import '../../../shared/api/family_resolver.dart';
import '../../session/domain/session.dart';
import '../domain/members.dart';

/// Family roster from the server: managed members (people without accounts) and adult accounts with their roles.
/// - Managed members are created/edited/removed here.
/// - Adults are listed read-only: their role changes and removal are separate server flows (invite, transfer, leave) that the
///   app screens do not offer yet, so those operations answer with a Failure instead of pretending to work.
/// - Per-person notification preferences are not stored on the server for managed members (kept in the app only).
class HttpMembersRepository implements MembersRepository {
  HttpMembersRepository(this._api, this._family);
  final ApiClient _api;
  final FamilyResolver _family;
  final _managedFamily = <String, String>{}; // managed member id -> family id

  static AppThemeMode _mode(String? t) => switch (t) {
    'senior' => AppThemeMode.senior,
    'kids' => AppThemeMode.kids,
    _ => AppThemeMode.standard,
  };
  static String _theme(AppThemeMode m) => switch (m) {
    AppThemeMode.senior => 'senior',
    AppThemeMode.kids => 'kids',
    _ => 'standard',
  };

  @override
  Future<Result<List<Member>>> all(String familyId) => guard(() async {
    final fid = await _family.resolve(familyId);
    final adults =
        ((await _api.get('/families/$fid/adults'))!['adults'] as List)
            .cast<Map<String, dynamic>>();
    final members =
        ((await _api.get('/families/$fid/members'))!['members'] as List)
            .cast<Map<String, dynamic>>();
    _managedFamily.clear();
    return [
      for (final a in adults)
        Member(
          id: a['account_id'] as String,
          name: a['display_name'] as String,
          phone: '',
          role: switch (a['role'] as String) {
            'caregiver' => UserRole.caregiver,
            'viewer' => UserRole.viewer,
            _ => UserRole.admin,
          },
          mode: AppThemeMode.standard,
        ),
      for (final m in members) _managed(m, fid),
    ];
  });

  Member _managed(Map<String, dynamic> m, String fid) {
    _managedFamily[m['id'] as String] = fid;
    return Member(
      id: m['id'] as String,
      name: m['display_name'] as String,
      phone: (m['phone'] as String?) ?? '',
      role: UserRole.member,
      mode: _mode(m['theme'] as String?),
    );
  }

  @override
  Future<Result<Member>> save(Member m) => guard(() async {
    final fid = _managedFamily[m.id];
    if (fid == null)
      return m; // adult: role/prefs are not editable through the API yet
    await _api.request(
      'PATCH',
      '/families/$fid/members/${m.id}',
      body: {'display_name': m.name, 'theme': _theme(m.mode), 'phone': m.phone},
    );
    return m;
  });

  @override
  Future<Result<Member>> add(
    String familyId, {
    required String name,
    required String phone,
    required UserRole role,
    required AppThemeMode mode,
  }) async {
    // Adults join through an invitation (POST /families/{id}/invitations); only managed profiles are created here.
    if (role != UserRole.member)
      return const Err(ValidationFailure('adult_requires_invite'));
    return guard(() async {
      final fid = await _family.resolve(familyId);
      final j = (await _api.post(
        '/families/$fid/members',
        body: {'display_name': name, 'theme': _theme(mode), 'phone': phone},
      ))!;
      return _managed(j, fid);
    });
  }

  @override
  Future<Result<void>> remove(String id) async {
    final fid = _managedFamily[id];
    if (fid == null)
      return const Err(PermissionFailure('adult_removal_unsupported'));
    return guard(() async {
      await _api.request('DELETE', '/families/$fid/members/$id');
      _managedFamily.remove(id);
    });
  }
}

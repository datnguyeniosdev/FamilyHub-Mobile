import 'package:core/core.dart';

import '../../../shared/api/api_client.dart';
import '../../../shared/api/family_resolver.dart';
import '../../session/domain/session.dart';
import '../domain/family_setup.dart';

/// Create a family and invite adults with a short code, join with a code. Server mapping:
/// - createFamily = POST /families + POST /families/{id}/invitations (role caregiver);
/// - preview/join use the 8-character code (POST /invitations/preview, /invitations/redeem);
/// - renew = revoke the old invitation + create a new one; revoke = DELETE /invitations/{id}.
/// Joining by code makes the signed-in adult a caregiver (the role the invitation carries).
class HttpFamilySetupRepository implements FamilySetupRepository {
  HttpFamilySetupRepository(this._api, this._family);
  final ApiClient _api;
  final FamilyResolver _family;

  FamilyInvite _invite(Map<String, dynamic> j, String name, String familyId) =>
      FamilyInvite(
        familyName: name,
        code: j['code'] as String,
        expiresAt: DateTime.parse(j['expires_at'] as String).toLocal(),
        id: j['id'] as String,
        familyId: familyId,
      );

  @override
  Future<Result<FamilyInvite>> createFamily(String name) => guard(() async {
    final f = (await _api.post('/families', body: {'name': name.trim()}))!;
    _family.reset(); // the user's first family may have changed
    final fid = f['id'] as String;
    final i = (await _api.post(
      '/families/$fid/invitations',
      body: {'role': 'caregiver'},
    ))!;
    return _invite(i, f['name'] as String, fid);
  });

  @override
  Future<Result<FamilyPreview>> preview(String code) => guard(() async {
    final j = (await _api.post(
      '/invitations/preview',
      body: {'code': FamilySetupRules.normalizeCode(code)},
    ))!;
    return FamilyPreview(
      name: j['family_name'] as String,
      memberCount: j['member_count'] as int,
      adminName: j['admin_name'] as String,
    );
  });

  @override
  Future<Result<FamilyInvite>> renew(FamilyInvite invite) => guard(() async {
    final fid = invite.familyId!;
    if (invite.id != null)
      await _api.request('DELETE', '/invitations/${invite.id}');
    final i = (await _api.post(
      '/families/$fid/invitations',
      body: {'role': 'caregiver'},
    ))!;
    return _invite(i, invite.familyName, fid);
  });

  @override
  Future<Result<FamilyInvite>> revoke(FamilyInvite invite) => guard(() async {
    if (invite.id != null)
      await _api.request('DELETE', '/invitations/${invite.id}');
    return invite.copyWith(revoked: true);
  });

  @override
  Future<Result<UserRole>> join(String code) => guard(() async {
    final j = (await _api.post(
      '/invitations/redeem',
      body: {'code': FamilySetupRules.normalizeCode(code)},
    ))!;
    _family.reset();
    return switch (j['role'] as String) {
      'viewer' => UserRole.viewer,
      'organizer' => UserRole.admin,
      _ => UserRole.caregiver,
    };
  });
}

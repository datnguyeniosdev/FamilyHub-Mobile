import 'package:core/core.dart';

import '../../../shared/api/api_client.dart';
import '../../../shared/api/family_resolver.dart';

/// Version of the notice shown when someone agrees to the "nearby helper" arrangement. Recorded by the server.
const sosNoticeVersion = '2026-12';

class SosPolicy {
  const SosPolicy({
    required this.intervalSeconds,
    required this.escalateToNearby,
    this.locationLabel,
    this.consentedMemberIds = const [],
  });
  final int intervalSeconds;
  final bool escalateToNearby;

  /// Typed by the organizer (never GPS); shown only to accepted helpers after they open the alert.
  final String? locationLabel;

  /// Members whose consent to this arrangement is on record (read-only, from the server).
  final List<String> consentedMemberIds;
}

class SosContact {
  const SosContact({
    required this.id,
    required this.name,
    required this.status,
    this.code,
  });
  final String id;
  final String name;

  /// invited | accepted
  final String status;

  /// One-time code to hand to the helper; present only right after creation.
  final String? code;
}

class HelperInfo {
  const HelperInfo({
    required this.requestId,
    required this.memberName,
    required this.state,
    this.locationLabel,
  });
  final String requestId;
  final String memberName;
  final String state;
  final String? locationLabel;
}

/// SOS escalation settings and the nearby-helper role. Nothing here sends an alert; it only configures who may be told
/// when the family does not respond. Escalation is OFF by default and also needs the member's (or guardian's) consent.
class SosSettingsApi {
  SosSettingsApi(this._api, this._family);
  final ApiClient _api;
  final FamilyResolver _family;

  Future<Result<SosPolicy>> policy(String selectedFamily) => guard(() async {
    final fid = await _family.resolve(selectedFamily);
    return _policy((await _api.get('/families/$fid/emergency-policy'))!);
  });

  Future<Result<SosPolicy>> setPolicy(String selectedFamily, SosPolicy p) =>
      guard(() async {
        final fid = await _family.resolve(selectedFamily);
        final j = await _api.request(
          'PUT',
          '/families/$fid/emergency-policy',
          body: {
            'interval_seconds': p.intervalSeconds,
            'escalate_to_nearby': p.escalateToNearby,
            'location_label': p.locationLabel,
          },
        );
        return _policy(j!);
      });

  Future<Result<void>> setConsent(
    String selectedFamily,
    String memberId, {
    required bool agreed,
  }) => guard(() async {
    final fid = await _family.resolve(selectedFamily);
    if (agreed) {
      await _api.post(
        '/families/$fid/members/$memberId/sos-consent',
        body: {'notice_version': sosNoticeVersion},
      );
    } else {
      await _api.request(
        'DELETE',
        '/families/$fid/members/$memberId/sos-consent',
      );
    }
  });

  Future<Result<SosContact>> addContact(String selectedFamily, String name) =>
      guard(() async {
        final fid = await _family.resolve(selectedFamily);
        final j = (await _api.post(
          '/families/$fid/emergency-contacts',
          body: {'display_name': name.trim()},
        ))!;
        return SosContact(
          id: j['id'] as String,
          name: j['display_name'] as String,
          status: j['status'] as String,
          code: j['code'] as String?,
        );
      });

  Future<Result<List<SosContact>>> contacts(String selectedFamily) =>
      guard(() async {
        final fid = await _family.resolve(selectedFamily);
        final j = (await _api.get('/families/$fid/emergency-contacts'))!;
        return [
          for (final c in (j['contacts'] as List).cast<Map<String, dynamic>>())
            SosContact(
              id: c['id'] as String,
              name: c['display_name'] as String,
              status: c['status'] as String,
            ),
        ];
      });

  Future<Result<void>> revokeContact(String id) => guard(() async {
    await _api.request('DELETE', '/emergency-contacts/$id');
  });

  /// The helper (a signed-in adult) accepts the role with the code the organizer gave them.
  Future<Result<void>> acceptRole(String code) => guard(() async {
    await _api.post(
      '/emergency-contacts/redeem',
      body: {
        'code': code.trim().toUpperCase(),
        'notice_version': sosNoticeVersion,
      },
    );
  });

  /// After opening an alert: who needs help and where (the push itself carries no personal data).
  Future<Result<HelperInfo>> helperInfo(String requestId) => guard(() async {
    final j = (await _api.get('/emergency/requests/$requestId/helper-info'))!;
    return HelperInfo(
      requestId: j['request_id'] as String,
      memberName: j['member_name'] as String,
      state: j['state'] as String,
      locationLabel: j['location_label'] as String?,
    );
  });

  /// "Tôi đã nhận tin" from a helper or a family member. Stops further alerts.
  Future<Result<void>> acknowledge(String requestId) => guard(() async {
    await _api.post('/emergency/requests/$requestId/acknowledge');
  });

  SosPolicy _policy(Map<String, dynamic> j) => SosPolicy(
    intervalSeconds: (j['interval_seconds'] as num).toInt(),
    escalateToNearby: j['escalate_to_nearby'] as bool,
    locationLabel: j['location_label'] as String?,
    consentedMemberIds: [
      for (final id in (j['consented_member_ids'] as List? ?? const []))
        id as String,
    ],
  );
}

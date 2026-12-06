import 'dart:io' show Platform;

import 'package:core/core.dart';
import 'package:design_system/design_system.dart';

import '../../shared/api/api_client.dart';
import '../../shared/api/family_resolver.dart';
import '../members/domain/members.dart';
import '../session/domain/session.dart';
import 'pairing.dart';

/// Version of the privacy notice the person is shown at pairing. Recorded by the server as a consent record.
const pairingNoticeVersion = '2026-12';

/// Server-backed pairing (replaces the in-memory [PairingRepository] when the API is enabled).
/// Admin: [issue] / [hasDevice] / [revokeMember]. Member: [preview] then [redeem] (stores the member's tokens).
class PairingApi {
  PairingApi(this._api, this._family);
  final ApiClient _api;
  final FamilyResolver _family;

  static AppThemeMode _mode(String? t) => switch (t) {
    'senior' => AppThemeMode.senior,
    'kids' => AppThemeMode.kids,
    _ => AppThemeMode.standard,
  };

  /// A typed manual code is 8 characters; anything longer is the QR token.
  static Map<String, String> _secret(String raw) {
    final t = raw.trim();
    return t.length > 8 ? {'token': t} : {'code': t.toUpperCase()};
  }

  Future<Result<PairCode>> issue(
    String selectedFamily,
    Member m, {
    bool replaceDevices = false,
  }) => guard(() async {
    final fid = await _family.resolve(selectedFamily);
    final j = (await _api.post(
      '/families/$fid/members/${m.id}/pairing',
      body: {'replace_devices': replaceDevices},
    ))!;
    return PairCode(
      code: j['manual_code'] as String,
      qrToken: j['qr_token'] as String,
      memberId: m.id,
      name: m.name,
      role: UserRole.member,
      mode: m.mode,
      expiresAt: DateTime.parse(j['expires_at'] as String).toLocal(),
    );
  });

  /// Who an unused code is for, without using it up.
  Future<Result<PairCode>> preview(String raw) => guard(() async {
    final j = (await _api.post(
      '/pairing/preview',
      auth: false,
      body: _secret(raw),
    ))!;
    final m = j['member'] as Map<String, dynamic>;
    return PairCode(
      code: raw.trim(),
      memberId: m['id'] as String,
      name: m['display_name'] as String,
      role: UserRole.member,
      mode: _mode(m['theme'] as String?),
      expiresAt: DateTime.parse(j['expires_at'] as String).toLocal(),
    );
  });

  /// Uses the code and keeps the new device-bound session. The member never has adult permissions.
  Future<Result<PairCode>> redeem(String raw) => guard(() async {
    final j = (await _api.post(
      '/pairing/redeem',
      auth: false,
      body: {
        ..._secret(raw),
        'platform': Platform.isIOS ? 'ios' : 'android',
        'notice_version': pairingNoticeVersion,
      },
    ))!;
    await _api.tokens.save(
      j['access_token'] as String,
      j['refresh_token'] as String,
    );
    final m = j['member'] as Map<String, dynamic>;
    return PairCode(
      code: raw.trim(),
      memberId: m['id'] as String,
      name: m['display_name'] as String,
      role: UserRole.member,
      mode: _mode(m['theme'] as String?),
      expiresAt: DateTime.now(),
    );
  });

  Future<List<Map<String, dynamic>>> _devices(
    String selectedFamily,
    String memberId,
  ) async {
    final fid = await _family.resolve(selectedFamily);
    final j = (await _api.get('/families/$fid/devices'))!;
    return [
      for (final d in (j['devices'] as List).cast<Map<String, dynamic>>())
        if (d['member_id'] == memberId) d,
    ];
  }

  /// Admin only (device.manage). Other roles get a Failure, which the screen treats as "unknown".
  Future<Result<bool>> hasDevice(String selectedFamily, String memberId) =>
      guard(() async => (await _devices(selectedFamily, memberId)).isNotEmpty);

  Future<Result<void>> revokeMember(String selectedFamily, String memberId) =>
      guard(() async {
        for (final d in await _devices(selectedFamily, memberId)) {
          await _api.request('DELETE', '/devices/${d['id']}');
        }
      });

  /// Member device: is my session still valid? Used when the app returns to the foreground.
  Future<bool> sessionAlive() async {
    final r = await guard(() => _api.get('/member/occurrences/next'));
    return switch (r) {
      Err(:final failure) when failure is PermissionFailure => false,
      _ => true, // offline or other errors: do not sign the person out
    };
  }
}

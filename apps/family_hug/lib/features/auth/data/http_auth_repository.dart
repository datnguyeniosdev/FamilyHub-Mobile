import 'package:core/core.dart';

import '../../../shared/api/api_client.dart';
import '../../session/domain/session.dart';
import '../domain/auth.dart';

/// Real sign-in against the server. The identifier is an email or a 10-digit phone number (same as the form).
class HttpAuthRepository implements AuthRepository {
  HttpAuthRepository(this._api);
  final ApiClient _api;

  @override
  Future<Result<AuthUser>> login(String identifier, String password) =>
      guard(() async {
        final r = await _api.post(
          '/auth/login',
          body: {'identifier': identifier.trim(), 'password': password},
          auth: false,
        );
        return _store(r!);
      });

  @override
  Future<Result<AuthUser>> register(
    String name,
    String identifier,
    String password,
  ) => guard(() async {
    final r = await _api.post(
      '/auth/register',
      body: {
        'identifier': identifier.trim(),
        'password': password,
        'display_name': name.trim(),
      },
      auth: false,
    );
    return _store(r!);
  });

  /// The server has no email provider yet and answers NOT_CONFIGURED (501); the screen should say reset is unavailable.
  @override
  Future<Result<void>> requestReset(String identifier) => guard(() async {
    await _api.post(
      '/auth/password/forgot',
      body: {'email': identifier.trim()},
      auth: false,
    );
  });

  Future<AuthUser> _store(Map<String, dynamic> r) async {
    await _api.tokens.save(
      r['access_token'] as String,
      r['refresh_token'] as String,
    );
    final u = r['user'] as Map<String, dynamic>;
    return AuthUser(
      name: u['display_name'] as String,
      hasFamily: u['has_family'] as bool,
      // Server roles: organizer | caregiver | viewer. "Guardian" is an open product decision (Phase0 C1), so it is not sent.
      role: switch (u['role'] as String) {
        'caregiver' => UserRole.caregiver,
        'viewer' => UserRole.viewer,
        _ =>
          UserRole
              .admin, // organizer, or a new account about to create a family
      },
    );
  }
}

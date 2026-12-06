import 'package:core/core.dart';

import '../../session/domain/session.dart';
import '../domain/auth.dart';

/// Demo accounts until the backend exists. Real passwords are never stored client-side.
class InMemoryAuthRepository implements AuthRepository {
  InMemoryAuthRepository({this.latency = const Duration(milliseconds: 500)});
  final Duration latency;

  final _accounts =
      <String, ({String name, String password, bool hasFamily, UserRole role})>{
        'ha@familyhug.vn': (
          name: 'Mẹ Hà',
          password: 'familyhug',
          hasFamily: true,
          role: UserRole.admin,
        ),
        // Demo accounts for each role (same password), to try what each one may do.
        'cham@familyhug.vn': (
          name: 'Cô Chăm',
          password: 'familyhug',
          hasFamily: true,
          role: UserRole.caregiver,
        ),
        'giamho@familyhug.vn': (
          name: 'Chú Giám',
          password: 'familyhug',
          hasFamily: true,
          role: UserRole.guardian,
        ),
        'xem@familyhug.vn': (
          name: 'Dì Xem',
          password: 'familyhug',
          hasFamily: true,
          role: UserRole.viewer,
        ),
        'ba@familyhug.vn': (
          name: 'Bà Lan',
          password: 'familyhug',
          hasFamily: true,
          role: UserRole.member,
        ),
      };

  @override
  Future<Result<AuthUser>> login(String identifier, String password) async {
    await Future<void>.delayed(latency);
    final a = _accounts[identifier.trim().toLowerCase()];
    if (a == null) return const Err(NotFoundFailure());
    if (a.password != password) return const Err(PermissionFailure());
    return Ok(AuthUser(name: a.name, hasFamily: a.hasFamily, role: a.role));
  }

  @override
  Future<Result<AuthUser>> register(
    String name,
    String identifier,
    String password,
  ) async {
    await Future<void>.delayed(latency);
    final id = identifier.trim().toLowerCase();
    if (_accounts.containsKey(id)) {
      return const Err(ValidationFailure('exists'));
    }
    _accounts[id] = (
      name: name.trim(),
      password: password,
      hasFamily: false,
      role: UserRole.member,
    );
    return Ok(
      AuthUser(name: name.trim(), hasFamily: false, role: UserRole.member),
    );
  }

  @override
  Future<Result<void>> requestReset(String identifier) async {
    await Future<void>.delayed(latency);
    // Same answer whether or not the account exists: do not leak which accounts are registered.
    return const Ok(null);
  }
}

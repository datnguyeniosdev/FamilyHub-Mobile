import 'package:core/core.dart';

import '../../session/domain/session.dart';
import '../domain/family_setup.dart';

/// Demo codes: NGUYEN24 is valid, HETHAN01 is expired. Anything else is invalid.
class InMemoryFamilySetupRepository implements FamilySetupRepository {
  InMemoryFamilySetupRepository(
    this._clock, {
    this.latency = const Duration(milliseconds: 400),
  });
  final Clock _clock;
  final Duration latency;
  final _created = <String, FamilyInvite>{};

  @override
  Future<Result<FamilyInvite>> createFamily(String name) async {
    await Future<void>.delayed(latency);
    final code = 'HUG${(name.trim().hashCode.abs() % 90000 + 10000)}';
    final invite = FamilyInvite(
      familyName: name.trim(),
      code: code,
      expiresAt: _clock.now().add(const Duration(hours: 48)),
    );
    _created[code] = invite;
    return Ok(invite);
  }

  @override
  Future<Result<FamilyPreview>> preview(String code) async {
    await Future<void>.delayed(latency);
    final c = FamilySetupRules.normalizeCode(code);
    if (c == 'NGUYEN24') {
      return const Ok(
        FamilyPreview(
          name: 'Gia đình Nguyễn',
          memberCount: 5,
          adminName: 'Mẹ Hà',
        ),
      );
    }
    if (c == 'HETHAN01') return const Err(ExpiredFailure());
    final mine = _created[c];
    if (mine != null && !mine.revoked) {
      return mine.expiresAt.isBefore(_clock.now())
          ? const Err(ExpiredFailure())
          : Ok(
              FamilyPreview(
                name: mine.familyName,
                memberCount: 1,
                adminName: 'Bạn',
              ),
            );
    }
    return const Err(NotFoundFailure());
  }

  @override
  Future<Result<FamilyInvite>> renew(FamilyInvite invite) async {
    final n = invite.copyWith(
      revoked: false,
      expiresAt: _clock.now().add(const Duration(hours: 48)),
    );
    _created[invite.code] = n;
    return Ok(n);
  }

  @override
  Future<Result<FamilyInvite>> revoke(FamilyInvite invite) async {
    final n = invite.copyWith(revoked: true);
    _created[invite.code] = n;
    return Ok(n);
  }

  @override
  Future<Result<UserRole>> join(String code) async {
    await Future<void>.delayed(latency);
    return const Ok(UserRole.member);
  }
}

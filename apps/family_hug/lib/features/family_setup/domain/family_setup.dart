import 'package:core/core.dart';

import '../../session/domain/session.dart';

class FamilyInvite {
  const FamilyInvite({
    required this.familyName,
    required this.code,
    required this.expiresAt,
    this.revoked = false,
    this.id,
    this.familyId,
  });
  final String familyName;
  final String code;
  final DateTime expiresAt;
  final bool revoked;

  /// Server ids (null for the in-memory stand-in): needed to revoke and renew.
  final String? id;
  final String? familyId;
  String get link => 'https://familyhug.vn/join/$code';
  FamilyInvite copyWith({bool? revoked, DateTime? expiresAt}) => FamilyInvite(
    familyName: familyName,
    code: code,
    expiresAt: expiresAt ?? this.expiresAt,
    revoked: revoked ?? this.revoked,
    id: id,
    familyId: familyId,
  );
}

class FamilyPreview {
  const FamilyPreview({
    required this.name,
    required this.memberCount,
    required this.adminName,
  });
  final String name;
  final int memberCount;
  final String adminName;
}

/// Join uses core failures: [ExpiredFailure] for an old code, [NotFoundFailure] for a wrong one (spec C04).

abstract interface class FamilySetupRepository {
  Future<Result<FamilyInvite>> createFamily(String name);
  Future<Result<FamilyPreview>> preview(String code);
  Future<Result<FamilyInvite>> renew(FamilyInvite invite);
  Future<Result<FamilyInvite>> revoke(FamilyInvite invite);

  /// Uses the code: the signed-in person becomes a member of that family. Returns the role the family gave them.
  Future<Result<UserRole>> join(String code);
}

abstract final class FamilySetupRules {
  static String? familyName(String v) {
    final t = v.trim();
    if (t.length < 2) return 'Đặt tên gia đình (ít nhất 2 ký tự)';
    if (t.length > 40) return 'Tên tối đa 40 ký tự';
    return null;
  }

  static String normalizeCode(String v) =>
      v.trim().toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
}

import 'dart:math';

import 'package:core/core.dart';
import 'package:design_system/design_system.dart';

import '../session/domain/session.dart';

/// A one-time sign-in code an admin makes for one person (no email, no password).
class PairCode {
  const PairCode({
    required this.code,
    required this.memberId,
    required this.name,
    required this.role,
    required this.mode,
    required this.expiresAt,
    this.qrToken,
  });
  final String code;
  final String memberId;
  final String name;
  final UserRole role;
  final AppThemeMode mode;
  final DateTime expiresAt;

  /// Server pairing: the long single-use secret put in the QR (the short [code] is for typing). Null for the local stand-in.
  final String? qrToken;
  String get link => 'familyhug://pair/${qrToken ?? code}';
}

/// Stands in for the server until the backend exists: codes are single use, short lived, and an
/// account has ONE active device. The real server must repeat all of this.
class PairingRepository {
  PairingRepository(this._clock, {Random? random})
    : _random = random ?? Random.secure();
  static const ttl = Duration(minutes: 5);
  final Clock _clock;
  final Random _random;
  final _codes = <String, PairCode>{};
  final _used = <String>{};
  final _device =
      <String, String>{}; // memberId -> the one device allowed to be signed in

  PairCode issue({
    required String memberId,
    required String name,
    required UserRole role,
    required AppThemeMode mode,
  }) {
    // A new code replaces the old unused ones for this person.
    _codes.removeWhere((_, c) => c.memberId == memberId);
    String code;
    do {
      code = (100000 + _random.nextInt(900000)).toString();
    } while (_codes.containsKey(code) || _used.contains(code));
    return _codes[code] = PairCode(
      code: code,
      memberId: memberId,
      name: name,
      role: role,
      mode: mode,
      expiresAt: _clock.now().add(ttl),
    );
  }

  Result<PairCode> peek(String code) {
    final c = _codes[code.trim()];
    if (c == null) {
      return _used.contains(code.trim())
          ? const Err(ValidationFailure('used'))
          : const Err(NotFoundFailure());
    }
    if (!c.expiresAt.isAfter(_clock.now())) return const Err(ExpiredFailure());
    return Ok(c);
  }

  /// Signs [deviceId] in as the code's person. Any other device of that person is signed out.
  Result<PairCode> claim(String code, String deviceId) {
    final r = peek(code);
    if (r case Ok(:final value)) {
      _codes.remove(value.code);
      _used.add(value.code);
      _device[value.memberId] = deviceId;
    }
    return r;
  }

  /// False once this device was replaced or revoked: the app must sign out.
  bool isActive(String memberId, String deviceId) =>
      _device[memberId] == deviceId;

  bool hasDevice(String memberId) => _device.containsKey(memberId);

  /// Lost phone: the admin signs the person out everywhere.
  void revoke(String memberId) {
    _device.remove(memberId);
    _codes.removeWhere((_, c) => c.memberId == memberId);
  }
}

/// Reads a scanned QR or pasted text: our link `familyhug://pair/123456` or just the 6 digits.
/// Returns the 6-digit code, or null for anything else (other QR codes are ignored, never trusted).
String? parsePairCode(String raw) {
  final t = raw.trim();
  // 6 digits (local stand-in), 8 Crockford characters (server manual code) or the 43-character QR token (server).
  final m = RegExp(
    r'^(?:familyhug://pair/)?(\d{6}|[0-9A-HJKMNP-TV-Za-hjkmnp-tv-z]{8}|[A-Za-z0-9_-]{43})$',
  ).firstMatch(t);
  return m?.group(1);
}

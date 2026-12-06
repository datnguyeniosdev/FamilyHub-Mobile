import 'package:core/core.dart';

import '../../session/domain/session.dart';

class AuthUser {
  const AuthUser({
    required this.name,
    required this.hasFamily,
    required this.role,
  });
  final String name;
  final bool hasFamily;
  final UserRole role;
}

abstract interface class AuthRepository {
  Future<Result<AuthUser>> login(String identifier, String password);
  Future<Result<AuthUser>> register(
    String name,
    String identifier,
    String password,
  );
  Future<Result<void>> requestReset(String identifier);
}

/// Pure validators, shared by screens and tests. Return a Vietnamese message or null when valid.
abstract final class AuthRules {
  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final _phone = RegExp(r'^0\d{9}$');

  static String? name(String v) =>
      v.trim().length < 2 ? 'Nhập tên của bạn (ít nhất 2 ký tự)' : null;
  static String? identifier(String v) {
    final t = v.trim();
    return _email.hasMatch(t) || _phone.hasMatch(t)
        ? null
        : 'Nhập email hoặc số điện thoại 10 số';
  }

  static String? password(String v) =>
      v.length < 8 ? 'Mật khẩu cần ít nhất 8 ký tự' : null;
}

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../session/session_controller.dart';

class AuthUiState {
  const AuthUiState({this.busy = false, this.error});
  final bool busy;
  final String? error;
}

/// Runs login / register / reset. One in-flight request at a time; errors become user-facing text here.
class AuthController extends Notifier<AuthUiState> {
  @override
  AuthUiState build() => const AuthUiState();

  Future<bool> login(String id, String pw) async {
    if (state.busy) return false;
    state = const AuthUiState(busy: true);
    final r = await ref.read(authRepositoryProvider).login(id, pw);
    switch (r) {
      case Ok(:final value):
        state = const AuthUiState();
        ref.read(sessionProvider.notifier)
          ..signIn(name: value.name)
          ..setRole(value.role);
        if (value.hasFamily) {
          ref.read(sessionProvider.notifier).joinFamily(role: value.role);
        }
        return true;
      case Err(:final failure):
        state = AuthUiState(
          error: switch (failure) {
            NotFoundFailure() =>
              'Không tìm thấy tài khoản này. Kiểm tra lại hoặc tạo tài khoản mới.',
            PermissionFailure() =>
              'Sai mật khẩu. Thử lại hoặc chọn "Quên mật khẩu".',
            _ => 'Chưa đăng nhập được. Kiểm tra mạng rồi thử lại.',
          },
        );
        return false;
    }
  }

  Future<bool> register(String name, String id, String pw) async {
    if (state.busy) return false;
    state = const AuthUiState(busy: true);
    final r = await ref.read(authRepositoryProvider).register(name, id, pw);
    switch (r) {
      case Ok(:final value):
        state = const AuthUiState();
        ref.read(sessionProvider.notifier).signIn(name: value.name);
        return true;
      case Err(:final failure):
        state = AuthUiState(
          error: failure is ValidationFailure
              ? 'Tài khoản này đã tồn tại. Hãy đăng nhập.'
              : 'Chưa tạo được tài khoản. Thử lại sau.',
        );
        return false;
    }
  }

  Future<bool> reset(String id) async {
    if (state.busy) return false;
    state = const AuthUiState(busy: true);
    final r = await ref.read(authRepositoryProvider).requestReset(id);
    state = r.isOk
        ? const AuthUiState()
        : const AuthUiState(error: 'Chưa gửi được. Thử lại sau.');
    return r.isOk;
  }

  void clearError() => state = const AuthUiState();
}

final authControllerProvider = NotifierProvider<AuthController, AuthUiState>(
  AuthController.new,
);

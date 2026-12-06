import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../session/domain/session.dart';

import '../../../app/providers.dart';
import '../domain/family_setup.dart';

class SetupState {
  const SetupState({
    this.busy = false,
    this.invite,
    this.preview,
    this.error,
    this.joining = false,
  });
  final bool busy;
  final FamilyInvite? invite;
  final FamilyPreview? preview;
  final String? error;

  /// True when the user is joining (becomes member); false when creating (becomes admin).
  final bool joining;

  SetupState copy({
    bool? busy,
    FamilyInvite? invite,
    FamilyPreview? preview,
    String? error,
    bool? joining,
    bool clearError = false,
    bool clearPreview = false,
  }) => SetupState(
    busy: busy ?? this.busy,
    invite: invite ?? this.invite,
    preview: clearPreview ? null : (preview ?? this.preview),
    error: clearError ? null : (error ?? this.error),
    joining: joining ?? this.joining,
  );
}

class SetupController extends Notifier<SetupState> {
  @override
  SetupState build() => const SetupState();

  FamilySetupRepository get _repo => ref.read(familySetupRepositoryProvider);
  String? _joinCode; // the code that was looked up successfully; used by [join]

  Future<bool> create(String name) async {
    if (state.busy) return false;
    state = state.copy(busy: true, joining: false, clearError: true);
    final r = await _repo.createFamily(name);
    if (r case Ok(:final value)) {
      state = state.copy(busy: false, invite: value);
      return true;
    }
    state = state.copy(
      busy: false,
      error: (r is Err<FamilyInvite> && r.failure is PlanLimitFailure)
          ? 'Gói của bạn chỉ tạo được ${(r.failure as PlanLimitFailure).max ?? 1} gia đình. Nâng cấp ở Cá nhân > Gói của bạn.'
          : 'Chưa tạo được gia đình. Thử lại sau.',
    );
    return false;
  }

  Future<bool> lookup(String code) async {
    if (state.busy) return false;
    state = state.copy(
      busy: true,
      joining: true,
      clearError: true,
      clearPreview: true,
    );
    final r = await _repo.preview(code);
    switch (r) {
      case Ok(:final value):
        _joinCode = code;
        state = state.copy(busy: false, preview: value);
        return true;
      case Err(:final failure):
        state = state.copy(
          busy: false,
          error: switch (failure) {
            ExpiredFailure() => 'Mã này đã hết hạn. Nhờ người mời gửi mã mới.',
            NotFoundFailure() => 'Mã không đúng. Kiểm tra lại từng ký tự.',
            _ => 'Chưa kiểm tra được mã. Thử lại sau.',
          },
        );
        return false;
    }
  }

  /// Uses the looked-up code. Returns the role the family gave this person, or null (with [SetupState.error] set) on failure.
  Future<UserRole?> join() async {
    final code = _joinCode;
    if (code == null || state.busy) return null;
    state = state.copy(busy: true, clearError: true);
    final r = await _repo.join(code);
    switch (r) {
      case Ok(:final value):
        state = state.copy(busy: false);
        return value;
      case Err():
        state = state.copy(
          busy: false,
          error: 'Chưa tham gia được. Kiểm tra mạng rồi thử lại.',
        );
        return null;
    }
  }

  Future<void> renew() async {
    final i = state.invite;
    if (i == null) return;
    if (await _repo.renew(i) case Ok(:final value)) {
      state = state.copy(invite: value);
    }
  }

  Future<void> revoke() async {
    final i = state.invite;
    if (i == null) return;
    if (await _repo.revoke(i) case Ok(:final value)) {
      state = state.copy(invite: value);
    }
  }
}

final setupControllerProvider = NotifierProvider<SetupController, SetupState>(
  SetupController.new,
);

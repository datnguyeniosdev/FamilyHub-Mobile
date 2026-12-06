import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../family/presentation/family_controller.dart';
import '../data/sos_settings_api.dart';

class SosSettingsState {
  const SosSettingsState(this.policy, this.contacts);
  final SosPolicy policy;
  final List<SosContact> contacts;
}

/// Plain-language reason for a failed settings call (Vietnamese source text).
String sosSettingsError(Failure f) => switch (f) {
  PermissionFailure() ||
  NotFoundFailure() => 'Chỉ chủ nhóm được thay đổi phần này.',
  NetworkFailure() => 'Chưa kết nối được. Kiểm tra mạng rồi thử lại.',
  ValidationFailure() => 'Thông tin chưa hợp lệ. Kiểm tra lại.',
  ExpiredFailure() =>
    'Mã không dùng được (sai, hết hạn hoặc đã dùng). Nhờ chủ nhóm tạo mã mới.',
  _ => 'Chưa làm được. Thử lại sau.',
};

/// Escalation policy, consent and nearby helpers of the selected family. Every mutation returns an error text or null.
class SosSettingsController extends AsyncNotifier<SosSettingsState> {
  SosSettingsApi get _api => ref.read(sosSettingsApiProvider);
  String get _family => ref.read(selectedFamilyProvider);

  @override
  Future<SosSettingsState> build() async {
    final family = ref.watch(selectedFamilyProvider);
    final p = await _api.policy(family);
    final c = await _api.contacts(family);
    final policy = p.fold((f) => throw f, (v) => v);
    return SosSettingsState(policy, c.fold((f) => throw f, (v) => v));
  }

  Future<String?> save({
    required bool escalate,
    required int seconds,
    String? label,
  }) async {
    final r = await _api.setPolicy(
      _family,
      SosPolicy(
        intervalSeconds: seconds,
        escalateToNearby: escalate,
        locationLabel: (label?.trim().isEmpty ?? true) ? null : label!.trim(),
      ),
    );
    return r.fold((f) => sosSettingsError(f), (p) {
      state = AsyncData(SosSettingsState(p, state.value?.contacts ?? const []));
      return null;
    });
  }

  Future<String?> setConsent(String memberId, bool agreed) async {
    final r = await _api.setConsent(_family, memberId, agreed: agreed);
    if (!r.isOk) return sosSettingsError((r as Err).failure);
    ref.invalidateSelf();
    return null;
  }

  /// Returns the new helper (with its one-time code) or the error text.
  Future<(String?, SosContact?)> addContact(String name) async {
    final r = await _api.addContact(_family, name);
    return r.fold((f) => (sosSettingsError(f), null), (c) {
      final cur = state.value;
      if (cur != null)
        state = AsyncData(SosSettingsState(cur.policy, [...cur.contacts, c]));
      return (null, c);
    });
  }

  Future<String?> revoke(String id) async {
    final r = await _api.revokeContact(id);
    if (!r.isOk) return sosSettingsError((r as Err).failure);
    final cur = state.value;
    if (cur != null)
      state = AsyncData(
        SosSettingsState(cur.policy, [
          for (final c in cur.contacts)
            if (c.id != id) c,
        ]),
      );
    return null;
  }
}

final sosSettingsControllerProvider =
    AsyncNotifierProvider<SosSettingsController, SosSettingsState>(
      SosSettingsController.new,
    );

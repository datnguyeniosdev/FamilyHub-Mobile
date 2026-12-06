import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../family/presentation/family_controller.dart';
import '../../session/domain/session.dart';
import '../../session/session_controller.dart';
import '../domain/members.dart';

/// All members of the selected family with role, style and notification preferences.
/// Mutations return a Vietnamese error text, or null when they worked.
class MembersController extends AsyncNotifier<List<Member>> {
  MembersRepository get _repo => ref.read(membersRepositoryProvider);

  /// Set when the last add was refused by the plan (so the screen can offer the upgrade instead of a generic error).
  PlanLimitFailure? lastPlanLimit;

  @override
  Future<List<Member>> build() async {
    final r = await _repo.all(ref.watch(selectedFamilyProvider));
    return r.fold((f) => throw f, (v) => v);
  }

  Member? byId(String id) => state.value?.where((m) => m.id == id).firstOrNull;

  Future<void> _put(Member m) async {
    final list = state.value;
    if (list == null) return;
    state = AsyncData([for (final x in list) x.id == m.id ? m : x]);
    await _repo.save(m);
  }

  /// G04. Never leaves the family without an admin; changing your own role also changes this device.
  Future<String?> setRole(String id, UserRole role) async {
    final list = state.value;
    final m = byId(id);
    if (list == null || m == null || m.role == role) return null;
    if (role == UserRole.member && !MemberRules.canLoseAdmin(list, m)) {
      return MemberRules.lastAdmin;
    }
    await _put(m.copyWith(role: role));
    if (id == ref.read(sessionProvider).userId) {
      ref.read(sessionProvider.notifier).setRole(role);
    }
    return null;
  }

  Future<void> setPrefs(String id, NotificationPrefs p) async {
    final m = byId(id);
    if (m != null) await _put(m.copyWith(prefs: p));
  }

  /// G05 for another person. For yourself use [SessionController.setMode] as well.
  Future<void> setMode(String id, AppThemeMode mode) async {
    final m = byId(id);
    if (m == null) return;
    await _put(m.copyWith(mode: mode));
    if (id == ref.read(sessionProvider).userId) {
      ref.read(sessionProvider.notifier).setMode(mode);
    }
  }

  Future<String?> add({
    required String name,
    required String phone,
    required UserRole role,
    required AppThemeMode mode,
  }) async {
    final r = await _repo.add(
      ref.read(selectedFamilyProvider),
      name: name,
      phone: phone,
      role: role,
      mode: mode,
    );
    lastPlanLimit = null;
    if (!r.isOk) {
      final f = (r as Err).failure;
      if (f is PlanLimitFailure) {
        lastPlanLimit = f;
        return 'Gói của bạn chỉ có tối đa ${f.max ?? 2} thành viên. Nâng cấp để thêm.';
      }
      return 'Chưa thêm được thành viên. Thử lại sau.';
    }
    ref.invalidateSelf();
    ref.invalidate(familyControllerProvider);
    await future;
    return null;
  }

  Future<String?> remove(String id) async {
    final list = state.value;
    final m = byId(id);
    if (list == null || m == null) return null;
    if (id == ref.read(sessionProvider).userId) {
      return 'Bạn không thể tự xóa mình. Dùng "Rời gia đình" trong Cá nhân.';
    }
    if (!MemberRules.canLoseAdmin(list, m)) return MemberRules.lastAdmin;
    await _repo.remove(id);
    ref.invalidateSelf();
    ref.invalidate(familyControllerProvider);
    await future;
    return null;
  }
}

final membersControllerProvider =
    AsyncNotifierProvider<MembersController, List<Member>>(
      MembersController.new,
    );

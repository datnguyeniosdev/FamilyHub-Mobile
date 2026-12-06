import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../pairing/pairing.dart';
import 'domain/session.dart';

/// Who is using the app and how it looks. Persisted so a restart keeps the user signed in.
class SessionController extends Notifier<Session> {
  static const _role = String.fromEnvironment('FH_ROLE');
  static const _mode = String.fromEnvironment('FH_MODE');

  /// Preview only: `--dart-define=FH_FAMILY=none` starts signed in without a family (to look at the set-up screens).
  static const _family = String.fromEnvironment('FH_FAMILY');

  @override
  Session build() {
    final p = ref.read(sharedPreferencesProvider);
    // ponytail: FH_ROLE / FH_MODE dart-defines are preview switches that also skip sign-in.
    final preview = _role.isNotEmpty || _mode.isNotEmpty;
    final mode =
        AppThemeMode.values.asNameMap()[_mode.isNotEmpty
            ? _mode
            : p.getString('fh.mode')] ??
        AppThemeMode.standard;
    final role = _role.isNotEmpty
        ? (UserRole.values.asNameMap()[_role] ?? UserRole.member)
        : (UserRole.values.asNameMap()[p.getString('fh.role')] ??
              UserRole.member);
    return Session(
      role: role,
      mode: mode,
      signedIn: preview || (p.getBool('fh.signedIn') ?? false),
      hasFamily: preview
          ? _family != 'none'
          : (p.getBool('fh.hasFamily') ?? false),
      displayName: p.getString('fh.name') ?? 'Mẹ Hà',
    );
  }

  void _set(Session s) {
    state = s;
    final p = ref.read(sharedPreferencesProvider);
    p
      ..setString('fh.mode', s.mode.name)
      ..setString('fh.role', s.role.name)
      ..setBool('fh.signedIn', s.signedIn)
      ..setBool('fh.hasFamily', s.hasFamily)
      ..setString('fh.name', s.displayName);
  }

  /// Each user picks their own style (G05 / L03 / C05).
  void setMode(AppThemeMode m) => _set(state.copyWith(mode: m));
  void setRole(UserRole r) => _set(state.copyWith(role: r));
  void setName(String n) => _set(state.copyWith(displayName: n));
  void signIn({String? name}) =>
      _set(state.copyWith(signedIn: true, displayName: name));

  /// Signed in with an admin's code: the person, role and style come from the account.
  void signInPaired(PairCode c, String deviceId) {
    ref.read(sharedPreferencesProvider).setString('fh.pairMember', c.memberId);
    _set(
      state.copyWith(
        signedIn: true,
        hasFamily: true,
        role: c.role,
        mode: c.mode,
        displayName: c.name,
      ),
    );
  }

  void joinFamily({required UserRole role}) =>
      _set(state.copyWith(hasFamily: true, role: role));
  void leaveFamily() =>
      _set(state.copyWith(hasFamily: false, role: UserRole.member));
  void deleteAccount() {
    final p = ref.read(sharedPreferencesProvider);
    p.clear();
    state = const Session(
      role: UserRole.member,
      mode: AppThemeMode.standard,
      signedIn: false,
      hasFamily: false,
    );
  }

  void signOut() {
    ref.read(sharedPreferencesProvider).remove('fh.pairMember');
    _set(
      state.copyWith(signedIn: false, hasFamily: false, role: UserRole.member),
    );
  }
}

final sessionProvider = NotifierProvider<SessionController, Session>(
  SessionController.new,
);

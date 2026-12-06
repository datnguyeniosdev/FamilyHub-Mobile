import 'dart:async';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener, Widget;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../session/session_controller.dart';
import 'camera_view.dart';
import 'pairing.dart';
import 'pairing_api.dart';

final pairingRepositoryProvider = Provider<PairingRepository>(
  (ref) => PairingRepository(ref.watch(clockProvider)),
);

final pairingApiProvider = Provider<PairingApi>(
  (ref) => PairingApi(
    ref.watch(apiClientProvider),
    ref.watch(familyResolverProvider),
  ),
);

/// This install's id, made once. Only used to tell "the one allowed device" apart.
final deviceIdProvider = Provider<String>((ref) {
  final p = ref.read(sharedPreferencesProvider);
  var id = p.getString('fh.deviceId');
  if (id == null) {
    final r = Random.secure();
    id = List.generate(16, (_) => r.nextInt(16).toRadixString(16)).join();
    p.setString('fh.deviceId', id);
  }
  return id;
});

/// Signs in with a one-time code. Returns the refusal as a sentence, or null when signed in.
String? signInWithCode(WidgetRef ref, String code) {
  final device = ref.read(deviceIdProvider);
  switch (ref.read(pairingRepositoryProvider).claim(code, device)) {
    case Ok(:final value):
      ref.read(sessionProvider.notifier).signInPaired(value, device);
      return null;
    case Err(:final failure):
      return pairRefusal(failure);
  }
}

/// Server version of [signInWithCode]: the code is checked and used by the server, then this device is signed in.
Future<String?> signInWithCodeApi(WidgetRef ref, String code) async {
  switch (await ref.read(pairingApiProvider).redeem(code)) {
    case Ok(:final value):
      ref
          .read(sessionProvider.notifier)
          .signInPaired(value, ref.read(deviceIdProvider));
      return null;
    case Err(:final failure):
      return pairRefusal(failure);
  }
}

String pairRefusal(Failure f) => switch (f) {
  ExpiredFailure() => 'Mã đã hết hạn. Nhờ người quản lý tạo mã mới.',
  ValidationFailure() => 'Mã này đã được dùng. Nhờ người quản lý tạo mã mới.',
  _ => 'Không tìm thấy mã này. Kiểm tra lại các số.',
};

/// Signs this device out when the person signed in somewhere else or the admin revoked it.
/// Checked when the app comes back to the foreground (the server would also push it).
final deviceGuardProvider = Provider<void>((ref) {
  Future<void> check() async {
    final s = ref.read(sessionProvider);
    final member = ref
        .read(sharedPreferencesProvider)
        .getString('fh.pairMember');
    if (s.signedIn && ref.read(apiEnabledProvider))
      unawaited(ref.read(pushRegistrarProvider).sync());
    if (!s.signedIn || member == null) return;
    if (ref.read(apiEnabledProvider)) {
      // The server is the authority: a revoked or replaced device gets 401 and must sign out.
      if (!await ref.read(pairingApiProvider).sessionAlive()) {
        await ref.read(tokenStoreProvider).clear();
        ref.read(sessionProvider.notifier).signOut();
      }
      return;
    }
    if (!ref
        .read(pairingRepositoryProvider)
        .isActive(member, ref.read(deviceIdProvider))) {
      ref.read(sessionProvider.notifier).signOut();
    }
  }

  final l = AppLifecycleListener(onResume: check);
  ref.onDispose(l.dispose);
});

/// Builds the camera view. Swapped for a fake in tests (a simulator has no camera).
/// [onRaw] gets every decoded QR text; [onError] is told when the camera cannot be used.
typedef QrCameraBuilder =
    Widget Function(void Function(String raw) onRaw, void Function() onError);

final qrCameraBuilderProvider = Provider<QrCameraBuilder>(
  (ref) => realQrCamera,
);

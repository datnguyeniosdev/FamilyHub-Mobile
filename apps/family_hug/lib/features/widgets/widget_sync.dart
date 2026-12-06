import 'dart:async';

import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../checkin/presentation/checkin_controller.dart';
import '../family/presentation/family_controller.dart';
import '../schedules/presentation/schedules_controller.dart';
import '../session/domain/session.dart';
import '../session/session_controller.dart';
import '../settings/presentation/settings_controller.dart';
import 'widget_snapshot_builder.dart';

/// Keeps the native widgets in step with the app. Publishes whenever any input changes; failures never reach the UI.
final widgetSyncProvider = Provider<void>((ref) {
  if (!ref.read(widgetsEnabledProvider)) return;
  final publisher = ref.read(widgetPublisherProvider);
  final log = ref.read(loggerProvider);
  var pending = false;

  Future<void> push() async {
    if (pending) return;
    pending = true;
    await Future<void>.delayed(
      Duration.zero,
    ); // coalesce bursts of changes into one write
    pending = false;
    final session = ref.read(sessionProvider);
    if (!session.signedIn) return;
    try {
      await publisher.publish(
        buildWidgetSnapshot(
          now: ref.read(clockProvider).now(),
          checkIn: ref.read(checkInControllerProvider('oc-demo')).value,
          family: ref.read(familyControllerProvider).value,
          schedules: ref.read(schedulesControllerProvider).value ?? const [],
          settings: ref.read(settingsControllerProvider),
          isAdmin: session.role.seesFamily,
        ),
      );
    } on Object catch (e) {
      log.warn('widget publish failed', e);
    }
  }

  // A widget tap leaves the occurrence id in the App Group. Send it with the normal use case
  // (same id: idempotent), then publish the real result. Never trust the widget's own "done".
  Future<void> drain() async {
    if (!ref.read(sessionProvider).signedIn)
      return; // signed out: leave it, never act for nobody
    try {
      final id = await publisher.takePendingConfirm();
      if (id == null) return;
      await ref.read(checkInControllerProvider(id).future);
      await ref.read(checkInControllerProvider(id).notifier).confirm();
      await push();
    } on Object catch (e) {
      log.warn('widget pending confirm failed', e);
    }
  }

  final lifecycle = AppLifecycleListener(onResume: drain);
  ref
    ..onDispose(lifecycle.dispose)
    ..listen(checkInControllerProvider('oc-demo'), (_, _) => push())
    ..listen(familyControllerProvider, (_, _) => push())
    ..listen(schedulesControllerProvider, (_, _) => push())
    ..listen(settingsControllerProvider, (_, _) => push())
    ..listen(sessionProvider, (_, _) => push());
  unawaited(drain());
  push();
});

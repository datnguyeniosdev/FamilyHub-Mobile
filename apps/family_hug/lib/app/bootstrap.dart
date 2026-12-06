import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:native_services/native_services.dart';

import '../features/pairing/pairing_providers.dart';
import '../shared/push/local_sos_presenter.dart';
import '../features/watch/watch_sync.dart';
import '../features/widgets/widget_sync.dart';
import 'providers.dart';
import 'router.dart';

/// Starts native integrations. Each one fails soft: the app must work without notifications, widgets or Bluetooth.
final bootstrapProvider = FutureProvider<void>((ref) async {
  final log = ref.read(loggerProvider);
  final router = ref.read(routerProvider);

  final notifications = ref.read(notificationServiceProvider);
  try {
    await notifications.init();
    final sub = notifications.actions.listen((a) {
      switch (a.kind) {
        // Action button: same use case as the button in F01, same occurrence id (no duplicate events).
        case NotificationActionKind.confirm:
          ref.read(confirmOccurrenceProvider)(a.occurrenceId);
        case NotificationActionKind.open:
          router.go('/checkin/${a.occurrenceId}');
      }
    });
    ref.onDispose(sub.cancel);
    // SOS: a tap opens the right screen; remote data messages (once FCM feeds them) go through the seq rule.
    final port = ref.read(sosNotificationPortProvider);
    if (port != null) {
      final tapSub = port.sosTaps.listen((t) => router.go(routeForSosTap(t)));
      ref.onDispose(tapSub.cancel);
    }
    final handler = ref.read(remoteSosHandlerProvider);
    if (handler != null) {
      final msgSub = ref.read(pushMessageSourceProvider).messages.listen((m) => unawaited(handler.onMessage(m)));
      ref.onDispose(msgSub.cancel);
    }
  } on Object catch (e) {
    log.warn('notifications unavailable', e);
  }

  // Apple Watch / Wear OS companion: state out, requests in. Fails soft like the rest.
  try {
    ref.read(watchSyncProvider);
  } on Object catch (e) {
    log.warn('watch unavailable', e);
  }

  ref.read(deviceGuardProvider);
  if (ref.read(apiEnabledProvider)) {
    // Remote push token -> server (no-op until a PushTokenSource adapter exists).
    final push = ref.read(pushRegistrarProvider)..listen();
    unawaited(push.sync());
  }

  final widgets = ref.read(widgetPublisherProvider);
  try {
    await widgets.init();
    final sub = widgets.launches.listen(
      (uri) => router.go(uri.path.isEmpty ? '/' : uri.path),
    );
    ref.onDispose(sub.cancel);
    ref.read(widgetSyncProvider);
  } on Object catch (e) {
    log.warn('widgets unavailable', e);
  }
});

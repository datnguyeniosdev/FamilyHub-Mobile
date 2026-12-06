import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:native_services/native_services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Entry point for data messages that arrive while the app is in the background or terminated (Android: data-only SOS messages).
/// Runs in its own isolate, so it builds what it needs from scratch: the seq rule uses the same SharedPreferences store as the
/// foreground app, and the alert / silent cancel are drawn with the same notification ids, so a cancel replaces the alert.
///
/// iOS shows the alert itself from the APNs payload (localization keys `notif_<category>_title/_body`), and APNs replaces
/// notifications that share `apns-collapse-id` (the server sets it to the thread).
@pragma('vm:entry-point')
Future<void> fcmBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  final data = {for (final e in message.data.entries) e.key: '${e.value}'};
  final category = data['category'] ?? '';
  if (!category.startsWith('emergency')) return; // this handler only deals with SOS threads
  final prefs = await SharedPreferences.getInstance();
  await prefs.reload(); // the foreground isolate may have written a newer seq
  final notifications = LocalNotificationService();
  await notifications.init();
  await RemoteSosHandler(SosThreadTracker(PrefsSeqStore(prefs)), LocalSosPresenter(notifications)).onMessage(data);
}

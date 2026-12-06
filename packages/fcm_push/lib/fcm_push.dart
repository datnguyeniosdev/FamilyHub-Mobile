/// Optional FCM adapter. See README.md for the three steps that turn it on.
library;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'fcm_background.dart';
import 'fcm_gateway.dart';
import 'fcm_push_source.dart';

export 'fcm_background.dart' show fcmBackgroundHandler;
export 'fcm_gateway.dart' show FcmGateway, FirebaseGateway;
export 'fcm_push_source.dart' show FcmPushSource;

/// Initializes Firebase (needs the project's google-services.json / GoogleService-Info.plist), registers the background
/// handler and returns the source to plug into `pushTokenSourceProvider` and `pushMessageSourceProvider`.
/// Call once from `main()` before `runApp`. Throws if Firebase is not configured: the caller decides to continue without push.
Future<FcmPushSource> enableFcm() async {
  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(fcmBackgroundHandler);
  return FcmPushSource(FirebaseGateway());
}

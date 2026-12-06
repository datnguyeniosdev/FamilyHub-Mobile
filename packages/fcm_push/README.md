# fcm_push (optional)

Firebase Cloud Messaging adapter for the two ports in `native_services`: `PushTokenSource` (token + rotation) and
`PushMessageSource` (foreground data messages), plus `fcmBackgroundHandler` for background / terminated data messages
(Android SOS alerts and their silent cancel, using the same `seq` rule and notification ids as the foreground).

**This package is deliberately NOT a dependency of the app yet.** Adding it pulls Firebase into the native build, which fails
without the project's Firebase files. Nothing here has been run against Firebase (no credentials were available): it is
verified by unit tests with a fake gateway and by `flutter analyze` only.

## Turn it on (once per platform)
1. Create the Firebase project, then `flutterfire configure` (writes `google-services.json`,
   `GoogleService-Info.plist`, `firebase_options.dart`). iOS: upload an APNs auth key to Firebase, enable the Push
   Notifications and Background Modes > Remote notifications capabilities.
2. In `apps/family_hug/pubspec.yaml` add `fcm_push:` under `dependencies`. Android: apply the `com.google.gms.google-services` plugin.
3. In `main()` before `runApp`:
   ```dart
   final fcm = await enableFcm(); // from package:fcm_push/fcm_push.dart
   runApp(ProviderScope(overrides: [
     pushTokenSourceProvider.overrideWithValue(fcm),
     pushMessageSourceProvider.overrideWithValue(fcm),
     // ...existing overrides
   ], child: const App()));
   ```
   Ask for notification permission from a user action (`fcm.requestPermission()`), e.g. next to "Bật thông báo trên máy này".
4. iOS only: add the `notif_*` strings from `native/ios/Localizable/` to the Runner target (the server sends localization keys).

## How SOS messages behave
- Android: data-only messages. Foreground: `RemoteSosHandler` via `PushMessageSource`. Background/terminated: `fcmBackgroundHandler`.
  Both apply the `seq` rule and draw with `notificationIdForThread(thread)`, so a cancel replaces the alert silently.
- iOS: the OS shows the alert from the APNs payload and replaces notifications sharing `apns-collapse-id` (= the thread).
  The `seq` rule is not applied by the OS: if an old alert and a newer cancel were both queued offline, APNs keeps the newest
  per collapse id. Tapping opens `/helper/request/:id` or `/sos/incoming/sos:<id>` (see `routeForSosTap`).

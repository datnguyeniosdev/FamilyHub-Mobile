# Native extensions

Flutter cannot ship home-screen widgets or notification extensions, so these stay native.
Each file is a working starting point; wire it once per platform.

## iOS (Xcode, iOS 17+ for interactive widgets)

**The Widget Extension target `FamilyHugWidgets` is now part of `ios/Runner.xcodeproj`** (it builds from
`native/ios/WidgetExtension/*.swift`, bundle id `vn.familyhug.familyHug.widgets`, embedded in Runner), and Runner and the
extension both have the App Group `group.vn.familyhug.family_hug` (`Runner/Runner.entitlements`,
`FamilyHugWidgets/FamilyHugWidgets.entitlements`). What is left for you:

1. Build with `--dart-define=FH_WIDGETS=true` so the app writes widget data (off by default).
2. On a **real device**: Xcode > Runner and FamilyHugWidgets > Signing & Capabilities > pick your **Team**, and make sure
   the App Groups capability shows `group.vn.familyhug.family_hug` for both (Xcode registers it with your account).
3. Add the widget: long-press the Home Screen > Edit (or +) > search "Family" > Xác nhận nhanh, Tổng quan gia đình, Lịch
   tiếp theo, Cần giúp, Gọi người thân.
4. Notification Service Extension (`ios/NotificationServiceExtension/NotificationService.swift`) is still a template:
   File > New > Target > Notification Service Extension, then replace its source.
5. The URL scheme `familyhug` is already registered in Runner Info.plist.

The iOS plugin aborts the app if asked to store a null, so missing values are stored as empty strings and all readers
treat "" as "not set".

Widgets W02 to W05 are in `ios/WidgetExtension/FamilyWidgets.swift` (it also holds the single `@main` WidgetBundle that lists all five). The file type-checks against the iOS 17 SDK; add it to the same Widget Extension target.

## Android (Jetpack Glance)

1. Add the Compose compiler plugin and `androidx.glance:glance-appwidget` to `android/app/build.gradle.kts`.
2. Copy `android/glance/QuickCheckInWidget.kt` and `android/glance/FamilyWidgets.kt` (W02-W05 and their receivers) to `android/app/src/main/kotlin/vn/familyhug/family_hug/widgets/`.
3. Register the receiver in `AndroidManifest.xml` with `android:exported="true"`, the `APPWIDGET_UPDATE` filter and an `appwidget-provider` XML (resizable, min 2x2).
4. Declare `POST_NOTIFICATIONS`, `BLUETOOTH_SCAN`, `BLUETOOTH_CONNECT` (with `neverForLocation`) and the `familyhug://` intent filter.


## Quick Check-in widget (W01): states and rules

Both platforms implement the same states: pending (button), waiting (queued), confirmed, failed, not due, expired,
no request, stale (> 15 min), locked/hidden. Rules:

- The widget never says "confirmed" on its own. A tap writes `pendingConfirmId` and sets `checkInState = queued`
  ("Chờ gửi"); the app drains it on start and on resume with the normal confirm use case (same occurrence id, so it is
  idempotent) and publishes the real result. Tested in `apps/family_hug/test/widgets_test.dart`.
- "Sending" is not shown: a widget cannot observe the network call.
- Locked / redacted surfaces show "Đến giờ xác nhận" instead of the question; the iOS intent requires authentication.
- The widget body always opens the focused screen `familyhug:///checkin/{id}` as the fallback.
- iOS type-checks against the iOS 17 SDK; the Glance file is uncompiled until it is added to the app module.

## Watches

- `native/watchos/` - Apple Watch app + complications (SwiftUI). See its README and `check.sh`.
- `native/wearos/` - Wear OS app + tile + complication (Compose). See its README.
- Contract: `docs/watch-protocol.md`. Platform overview: `docs/platforms.md`.


## Remote push (FCM)
`packages/fcm_push` is an optional adapter (not yet a dependency of the app; see its README for the enable steps).
`native/ios/Localizable/{vi,en}.lproj/Localizable.strings` hold the `notif_<category>_title/_body` texts the server refers to
by key in the APNs payload: add them to the Runner target (File > Add Files, Localizations: Vietnamese + English). Android builds
its notification text in Dart from the data message, so it needs no strings file.

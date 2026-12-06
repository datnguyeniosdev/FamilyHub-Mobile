# Native service choices

Status: accepted

## Decision
Widgets: WidgetKit + App Intents (iOS 17) and Jetpack Glance (Android). Notifications: UNUserNotificationCenter and NotificationManager through flutter_local_notifications, plus a Notification Service Extension; FCM/APNs later. Bluetooth: flutter_blue_plus (BLE) for physical SOS or check-in buttons.

## Why
Widgets and extensions cannot be written in Dart, so they are native and share data through App Group / SharedPreferences via home_widget. All plugins sit behind ports in native_services so features stay testable and a plugin can be replaced. Bluetooth is optional and off by default; hardware UUIDs are placeholders until approved.

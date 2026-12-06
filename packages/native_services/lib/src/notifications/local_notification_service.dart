import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'notification_service.dart';
import 'sos_notification_port.dart';

/// Adapter over flutter_local_notifications (UNUserNotificationCenter on iOS, NotificationManager on Android).
/// The payload is the occurrence id; the action id says whether the user tapped the body or the confirm button.
class LocalNotificationService implements NotificationService, SosNotificationPort {
  LocalNotificationService([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const _confirmId = 'confirm';
  static const _iosCategory = 'checkin';
  static const _channel = 'checkin_reminders';

  final FlutterLocalNotificationsPlugin _plugin;
  final _controller = StreamController<NotificationAction>.broadcast();
  final _sosTaps = StreamController<SosNotificationTap>.broadcast();

  /// Payload of an SOS notification: `sos:<request id>:<family|helper>`. Reminders carry the bare occurrence id.
  static const _sosPrefix = 'sos:';
  static const _sosAlertChannel = 'sos_alerts';
  static const _sosUpdateChannel = 'sos_updates';

  @override
  Stream<NotificationAction> get actions => _controller.stream;

  @override
  Future<void> init() async {
    final settings = InitializationSettings(
      android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
        // iOS categories are static, so the action label is generic here (Android sets it per notification).
        notificationCategories: [
          DarwinNotificationCategory(
            _iosCategory,
            actions: [DarwinNotificationAction.plain(_confirmId, 'Xác nhận')],
          ),
        ],
      ),
    );
    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: _onResponse,
    );
  }

  void _onResponse(NotificationResponse r) {
    final id = r.payload;
    if (id == null) return;
    if (id.startsWith(_sosPrefix)) {
      final parts = id.split(':');
      if (parts.length == 3) _sosTaps.add(SosNotificationTap(requestId: parts[1], helper: parts[2] == 'helper'));
      return;
    }
    final kind = r.actionId == _confirmId
        ? NotificationActionKind.confirm
        : NotificationActionKind.open;
    _controller.add(NotificationAction(kind, id));
  }

  @override
  Future<bool> requestPermission() async {
    final ios = await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
    final android = await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    return (ios ?? android) ?? false;
  }

  @override
  Future<void> showReminder(ReminderNotification n) {
    final android = AndroidNotificationDetails(
      _channel,
      'Nhắc xác nhận',
      importance: Importance.high,
      priority: Priority.high,
      visibility: n.hideContentOnLockScreen
          ? NotificationVisibility.private
          : NotificationVisibility.public,
      actions: [
        AndroidNotificationAction(
          _confirmId,
          n.confirmLabel,
          showsUserInterface: false,
        ),
      ],
    );
    const ios = DarwinNotificationDetails(categoryIdentifier: _iosCategory);
    return _plugin.show(
      n.occurrenceId.hashCode & 0x7fffffff,
      n.title,
      n.body,
      NotificationDetails(android: android, iOS: ios),
      payload: n.occurrenceId,
    );
  }

  @override
  Future<void> cancel(String occurrenceId) =>
      _plugin.cancel(occurrenceId.hashCode & 0x7fffffff);

  @override
  Stream<SosNotificationTap> get sosTaps => _sosTaps.stream;

  @override
  Future<void> showSosAlert({
    required int id,
    required String requestId,
    required bool helper,
    required String title,
    required String body,
  }) {
    const android = AndroidNotificationDetails(
      _sosAlertChannel,
      'Cảnh báo khẩn cấp',
      importance: Importance.max,
      priority: Priority.max,
      category: AndroidNotificationCategory.alarm,
      visibility: NotificationVisibility.private, // content stays hidden on the lock screen
    );
    const ios = DarwinNotificationDetails(interruptionLevel: InterruptionLevel.timeSensitive);
    return _plugin.show(
      id,
      title,
      body,
      const NotificationDetails(android: android, iOS: ios),
      payload: '$_sosPrefix$requestId:${helper ? 'helper' : 'family'}',
    );
  }

  @override
  Future<void> showSosCancelled({required int id, required String title, required String body}) {
    const android = AndroidNotificationDetails(
      _sosUpdateChannel,
      'Cập nhật khẩn cấp',
      importance: Importance.low, // silent: no sound, no heads-up
      priority: Priority.low,
      playSound: false,
      enableVibration: false,
      onlyAlertOnce: true,
    );
    const ios = DarwinNotificationDetails(presentSound: false, interruptionLevel: InterruptionLevel.passive);
    return _plugin.show(id, title, body, const NotificationDetails(android: android, iOS: ios));
  }
}

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:home_widget/home_widget.dart';

import 'widget_publisher.dart';

/// Adapter over home_widget. The widgets themselves are native: WidgetKit + App Intents (iOS), Jetpack Glance (Android).
/// See /native for the extension sources.
class HomeWidgetPublisher implements WidgetPublisher {
  const HomeWidgetPublisher({
    this.appGroupId = 'group.vn.familyhug.family_hug',
  });

  final String appGroupId;
  static const _iosKinds = [
    'QuickCheckInWidget',
    'FamilyOverviewWidget',
    'NextScheduleWidget',
    'EmergencyWidget',
    'FamilyCallWidget',
  ];
  static const _androidKinds = [
    'vn.familyhug.family_hug.widgets.QuickCheckInReceiver',
    'vn.familyhug.family_hug.widgets.FamilyOverviewReceiver',
    'vn.familyhug.family_hug.widgets.NextScheduleReceiver',
    'vn.familyhug.family_hug.widgets.EmergencyReceiver',
    'vn.familyhug.family_hug.widgets.FamilyCallReceiver',
  ];

  /// The iOS plugin aborts the whole app when asked to store null ("non-property list object null"), so a missing
  /// value is stored as an empty string and every reader (Swift, Kotlin, Dart) treats "" as "not set".
  static Future<bool?> _str(String key, String? value) =>
      HomeWidget.saveWidgetData<String>(key, value ?? '');

  @override
  Future<void> init() => HomeWidget.setAppGroupId(appGroupId);

  @override
  Stream<Uri> get launches =>
      HomeWidget.widgetClicked.where((u) => u != null).cast<Uri>();

  @override
  Future<String?> takePendingConfirm() async {
    final id = await HomeWidget.getWidgetData<String>('pendingConfirmId');
    if (id == null || id.isEmpty) return null;
    await _str('pendingConfirmId', null);
    return id;
  }

  @override
  Future<void> publish(WidgetSnapshot s) async {
    await Future.wait([
      _str('occurrenceId', s.occurrenceId),
      _str('checkInState', s.checkInState),
      _str('dueLabel', s.dueLabel),
      _str('question', s.question),
      _str('actionLabel', s.actionLabel),
      _str('confirmedAt', s.confirmedAt?.toIso8601String()),
      _str('familyName', s.familyName),
      HomeWidget.saveWidgetData<int>('confirmedCount', s.confirmedCount),
      HomeWidget.saveWidgetData<int>('pendingCount', s.pendingCount),
      HomeWidget.saveWidgetData<int>('overdueCount', s.overdueCount),
      _str('nextTime', s.nextTime),
      _str('nextQuestion', s.nextQuestion),
      _str('callName', s.callName),
      _str('callPhone', s.callPhone),
      HomeWidget.saveWidgetData<bool>('hideSensitive', s.hideSensitive),
      _str('updatedAt', s.updatedAt.toIso8601String()),
    ]);
    // Each platform only knows its own widgets: asking iOS for an Android receiver (or the reverse) throws.
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      for (final k in _iosKinds) {
        await HomeWidget.updateWidget(iOSName: k);
      }
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      for (final k in _androidKinds) {
        await HomeWidget.updateWidget(qualifiedAndroidName: k);
      }
    }
  }
}

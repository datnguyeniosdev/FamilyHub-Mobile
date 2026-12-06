import '../../features/schedules/domain/schedules.dart';

/// Server routine type (stable id) -> the app's CheckKind (question, label, icon). Unknown types fall back to custom.
CheckKind kindForServerType(String type) => switch (type) {
  'daily_checkin' || 'good_morning' => CheckKind.health,
  'medication' => CheckKind.medicine,
  'arrived_school' => CheckKind.school,
  'arrived_home' => CheckKind.home,
  'meal' => CheckKind.meal,
  'arrived_work' => CheckKind.work,
  'good_night' => CheckKind.sleep,
  'arrived_safely' => CheckKind.arrival,
  _ => CheckKind.custom,
};

/// App CheckKind -> server routine type (for creating routines).
String serverTypeForKind(CheckKind k) => switch (k) {
  CheckKind.health => 'daily_checkin',
  CheckKind.medicine => 'medication',
  CheckKind.school => 'arrived_school',
  CheckKind.home => 'arrived_home',
  CheckKind.meal => 'meal',
  CheckKind.work => 'arrived_work',
  CheckKind.sleep => 'good_night',
  CheckKind.arrival => 'arrived_safely',
  CheckKind.custom => 'custom',
};

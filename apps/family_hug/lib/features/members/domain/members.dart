import 'package:core/core.dart';
import 'package:design_system/design_system.dart';

import '../../session/domain/session.dart';

/// What a person wants to be told about. SOS can never be switched off: it is the safety net.
class NotificationPrefs {
  const NotificationPrefs({
    this.reminders = true,
    this.overdueAlerts = true,
    this.sound = true,
    this.quietHours = false,
    this.confirmations = false,
  });
  final bool reminders;
  final bool overdueAlerts;
  final bool sound;
  final bool quietHours;

  /// false = Peace of Mind (only exceptions and SOS). true = Stay Connected (also "X confirmed").
  /// Confirmations always update the dashboard either way (spec F09).
  final bool confirmations;
  bool get sosAlerts => true;

  NotificationPrefs copyWith({
    bool? reminders,
    bool? overdueAlerts,
    bool? sound,
    bool? quietHours,
    bool? confirmations,
  }) => NotificationPrefs(
    reminders: reminders ?? this.reminders,
    overdueAlerts: overdueAlerts ?? this.overdueAlerts,
    sound: sound ?? this.sound,
    quietHours: quietHours ?? this.quietHours,
    confirmations: confirmations ?? this.confirmations,
  );
}

enum NotificationKind { reminder, overdue, confirmed, sos }

/// Single place that decides whether a notification may reach a person right now.
/// Used by local scheduling today and by the push gateway later. Quiet hours: 22:00-06:00, SOS always passes.
abstract final class NotificationPolicy {
  static bool inQuietHours(DateTime now) => now.hour >= 22 || now.hour < 6;

  static bool shouldNotify(
    NotificationKind kind,
    NotificationPrefs p,
    DateTime now,
  ) => switch (kind) {
    NotificationKind.sos => true,
    NotificationKind.reminder =>
      p.reminders && !(p.quietHours && inQuietHours(now)),
    NotificationKind.confirmed =>
      p.confirmations && !(p.quietHours && inQuietHours(now)),
    NotificationKind.overdue =>
      p.overdueAlerts && !(p.quietHours && inQuietHours(now)),
  };
}

class Member {
  const Member({
    required this.id,
    required this.name,
    required this.phone,
    required this.role,
    required this.mode,
    this.prefs = const NotificationPrefs(),
  });
  final String id;
  final String name;
  final String phone;
  final UserRole role;
  final AppThemeMode mode;
  final NotificationPrefs prefs;

  Member copyWith({
    UserRole? role,
    AppThemeMode? mode,
    NotificationPrefs? prefs,
  }) => Member(
    id: id,
    name: name,
    phone: phone,
    role: role ?? this.role,
    mode: mode ?? this.mode,
    prefs: prefs ?? this.prefs,
  );
}

abstract interface class MembersRepository {
  Future<Result<List<Member>>> all(String familyId);
  Future<Result<Member>> save(Member m);
  Future<Result<Member>> add(
    String familyId, {
    required String name,
    required String phone,
    required UserRole role,
    required AppThemeMode mode,
  });
  Future<Result<void>> remove(String id);
}

abstract final class MemberRules {
  static final _phone = RegExp(r'^0\d{9}$');
  static String? name(String v) =>
      v.trim().length < 2 ? 'Nhập tên (ít nhất 2 ký tự)' : null;
  static String? phone(String v) => _phone.hasMatch(v.trim())
      ? null
      : 'Số điện thoại gồm 10 số, bắt đầu bằng 0';

  static const lastAdmin =
      'Cần ít nhất một quản trị viên. Hãy chọn người khác làm quản trị trước.';

  /// True when [target] may be demoted or removed without leaving the family with no admin.
  static bool canLoseAdmin(List<Member> all, Member target) =>
      target.role != UserRole.admin ||
      all.where((m) => m.role == UserRole.admin).length > 1;
}

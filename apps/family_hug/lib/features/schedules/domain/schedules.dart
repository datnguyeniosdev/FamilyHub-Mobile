import 'package:core/core.dart';
import 'package:design_system/design_system.dart';

/// What the person is asked. The question and the button label are fixed per kind so they stay short.
enum CheckKind {
  health('Hôm nay có khỏe không?', 'Tôi vẫn khỏe', 'Sức khỏe', AppIcon.heart),
  medicine(
    'Bạn đã uống thuốc chưa?',
    'Đã uống thuốc',
    'Uống thuốc',
    AppIcon.pill,
  ),
  school(
    'Con đã đến trường chưa?',
    'Đã đến trường',
    'Đến trường',
    AppIcon.school,
  ),
  home('Bạn đã về nhà chưa?', 'Đã về nhà', 'Về nhà', AppIcon.home),
  meal('Bạn đã ăn cơm chưa?', 'Đã ăn cơm', 'Ăn cơm', AppIcon.utensils),
  work(
    'Bạn đã đến công ty chưa?',
    'Đã đến công ty',
    'Đến công ty',
    AppIcon.briefcase,
  ),
  sleep('Bạn chuẩn bị đi ngủ chưa?', 'Chuẩn bị đi ngủ', 'Đi ngủ', AppIcon.moon),
  arrival('Bạn đã đến nơi chưa?', 'Đã đến nơi', 'Đến nơi', AppIcon.mapPin),
  custom('', 'Xác nhận', 'Tùy chỉnh', AppIcon.sparkles);

  const CheckKind(this.question, this.action, this.title, this.icon);
  final String question;
  final String action;
  final String title;
  final AppIcon icon;
}

/// H05: how persistent reminders are and when a missing confirmation turns into "overdue".
class ReminderRules {
  const ReminderRules({
    this.repeatEveryMin = 10,
    this.overdueAfterMin = 30,
    this.notifyAdmins = true,
  });
  final int repeatEveryMin; // 0 = remind once
  final int overdueAfterMin;
  final bool notifyAdmins;

  ReminderRules copyWith({
    int? repeatEveryMin,
    int? overdueAfterMin,
    bool? notifyAdmins,
  }) => ReminderRules(
    repeatEveryMin: repeatEveryMin ?? this.repeatEveryMin,
    overdueAfterMin: overdueAfterMin ?? this.overdueAfterMin,
    notifyAdmins: notifyAdmins ?? this.notifyAdmins,
  );
  static const repeatOptions = [0, 5, 10, 15];
  static const overdueOptions = [15, 30, 60];
}

class Schedule {
  const Schedule({
    required this.id,
    required this.familyId,
    required this.memberIds,
    required this.kind,
    required this.minutes,
    required this.weekdays,
    this.customQuestion = '',
    this.rules = const ReminderRules(),
    this.active = true,
    this.pausedUntil,
    this.pausedFrom,
    this.skipNext = false,
  });
  final String id;
  final String familyId;
  final List<String> memberIds;
  final CheckKind kind;
  final int minutes; // minutes after midnight
  final Set<int> weekdays; // 1 = Monday ... 7 = Sunday
  final String customQuestion;
  final ReminderRules rules;
  final bool active;

  /// Paused through the end of this day (inclusive). Null = not paused by date.
  final DateTime? pausedUntil;

  /// First paused day. Null = from now. A future date means the pause is booked ahead (holiday).
  final DateTime? pausedFrom;

  /// Skip only the next occurrence, then carry on (spec F13 "skip occurrence").
  final bool skipNext;

  /// Paused schedules do not remind and never count as overdue (spec F13).
  bool isPaused(DateTime now) {
    if (!active) return true;
    final u = pausedUntil;
    if (u == null) return false;
    final d = _day(now);
    final from = pausedFrom == null ? null : _day(pausedFrom!);
    return !d.isAfter(_day(u)) && (from == null || !d.isBefore(from));
  }

  /// Short text for lists: why and until when it is quiet. Null when running normally.
  String? pauseLabel(DateTime now) {
    if (!active) return 'Tạm dừng đến khi bật lại';
    final u = pausedUntil;
    if (u != null && !_day(now).isAfter(_day(u))) {
      final from = pausedFrom == null ? null : _day(pausedFrom!);
      if (from != null && from.isAfter(_day(now))) {
        return 'Tạm dừng từ ${_dm(from)} đến ${_dm(u)}';
      }
      return _day(now) == _day(u)
          ? 'Tạm dừng hôm nay'
          : 'Tạm dừng đến ${_dm(u)}';
    }
    return skipNext ? 'Bỏ qua lần tới' : null;
  }

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
  static String _dm(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

  /// Back to running: clears every kind of pause.
  Schedule resumed() => Schedule(
    id: id,
    familyId: familyId,
    memberIds: memberIds,
    kind: kind,
    minutes: minutes,
    weekdays: weekdays,
    customQuestion: customQuestion,
    rules: rules,
  );

  String get question =>
      kind == CheckKind.custom ? customQuestion : kind.question;
  String get timeLabel => ScheduleRules.hm(minutes);
  String get daysLabel => ScheduleRules.days(weekdays);

  Schedule copyWith({
    List<String>? memberIds,
    CheckKind? kind,
    int? minutes,
    Set<int>? weekdays,
    String? customQuestion,
    ReminderRules? rules,
    bool? active,
    DateTime? pausedUntil,
    DateTime? pausedFrom,
    bool? skipNext,
  }) => Schedule(
    id: id,
    familyId: familyId,
    memberIds: memberIds ?? this.memberIds,
    kind: kind ?? this.kind,
    minutes: minutes ?? this.minutes,
    weekdays: weekdays ?? this.weekdays,
    customQuestion: customQuestion ?? this.customQuestion,
    rules: rules ?? this.rules,
    active: active ?? this.active,
    pausedUntil: pausedUntil ?? this.pausedUntil,
    pausedFrom: pausedFrom ?? this.pausedFrom,
    skipNext: skipNext ?? this.skipNext,
  );
}

abstract interface class SchedulesRepository {
  Future<Result<List<Schedule>>> all(String familyId);

  /// Creates when [s.id] is empty, otherwise updates. Returns the saved schedule.
  Future<Result<Schedule>> save(Schedule s);
  Future<Result<void>> delete(String id);
}

abstract final class ScheduleRules {
  /// This weekend (Sat-Sun), or just today when today is Sunday.
  static (DateTime, DateTime) weekend(DateTime now) {
    final d = DateTime(now.year, now.month, now.day);
    if (d.weekday == DateTime.sunday) return (d, d);
    final sat = DateTime(
      d.year,
      d.month,
      d.day + (DateTime.saturday - d.weekday),
    );
    return (sat, DateTime(sat.year, sat.month, sat.day + 1));
  }

  /// School summer break, 1 Jun - 31 Aug: this year's, or next year's once it is over.
  static (DateTime, DateTime) summerBreak(DateTime now) {
    final y =
        DateTime(
          now.year,
          8,
          31,
        ).isBefore(DateTime(now.year, now.month, now.day))
        ? now.year + 1
        : now.year;
    return (DateTime(y, 6, 1), DateTime(y, 8, 31));
  }

  static const dayNames = {
    1: 'T2',
    2: 'T3',
    3: 'T4',
    4: 'T5',
    5: 'T6',
    6: 'T7',
    7: 'CN',
  };
  static const everyDay = {1, 2, 3, 4, 5, 6, 7};
  static const weekdaysOnly = {1, 2, 3, 4, 5};

  static String hm(int m) =>
      '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

  static String days(Set<int> d) {
    if (d.length == 7) return 'Mỗi ngày';
    if (d.length == 5 && d.containsAll(weekdaysOnly)) return 'Thứ 2 - Thứ 6';
    final sorted = d.toList()..sort();
    return sorted.map((x) => dayNames[x]).join(', ');
  }

  static String? members(List<String> ids) =>
      ids.isEmpty ? 'Chọn ít nhất một người' : null;
  static String? question(CheckKind k, String custom) =>
      k == CheckKind.custom && custom.trim().length < 3
      ? 'Nhập câu hỏi (ít nhất 3 ký tự)'
      : null;
  static String? weekdays(Set<int> d) =>
      d.isEmpty ? 'Chọn ít nhất một ngày' : null;
}

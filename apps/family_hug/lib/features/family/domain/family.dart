import 'package:core/core.dart';

enum MemberStatus { confirmed, pending, overdue }

/// How late, in three levels (user-approved thresholds): light under 30 minutes, medium 30-60, heavy over 60.
/// Always shown as text and icon, never colour alone.
enum OverdueLevel {
  light,
  medium,
  heavy;

  static OverdueLevel of(int minutes) => minutes > 60
      ? OverdueLevel.heavy
      : (minutes >= 30 ? OverdueLevel.medium : OverdueLevel.light);
}

/// "2 giờ 10", "1 giờ", "45 phút". Short on purpose: it sits next to a name.
String overdueLabel(int minutes) {
  if (minutes < 60) return '$minutes phút';
  final h = minutes ~/ 60, m = minutes % 60;
  return m == 0 ? '$h giờ' : '$h giờ ${m.toString().padLeft(2, '0')}';
}

/// Reminder is a one-tap action: it updates in place (idle -> sending -> sent/failed).
enum ReminderState { idle, sending, sent, failed }

class FamilyMember {
  const FamilyMember({
    required this.id,
    required this.name,
    required this.question,
    required this.timeLabel,
    required this.status,
    required this.phone,
    this.confirmedAt,
    this.remindedAt,
    this.reminder = ReminderState.idle,
    this.overdueMinutes = 0,
  });
  final String id;
  final String name;
  final String question;
  final String timeLabel;
  final MemberStatus status;
  final String phone;
  final DateTime? confirmedAt;
  final DateTime? remindedAt;
  final ReminderState reminder;

  /// Minutes past the due time. Only meaningful when [status] is overdue.
  final int overdueMinutes;

  OverdueLevel get level => OverdueLevel.of(overdueMinutes);

  FamilyMember copyWith({ReminderState? reminder, DateTime? remindedAt}) =>
      FamilyMember(
        id: id,
        name: name,
        question: question,
        timeLabel: timeLabel,
        status: status,
        phone: phone,
        confirmedAt: confirmedAt,
        remindedAt: remindedAt ?? this.remindedAt,
        reminder: reminder ?? this.reminder,
        overdueMinutes: overdueMinutes,
      );
}

class FamilyOverview {
  const FamilyOverview({
    required this.id,
    required this.name,
    required this.members,
    required this.sosToday,
    this.updatedAt,
  });
  final String id;
  final String name;
  final List<FamilyMember> members;
  final int sosToday;

  /// When this data was last fetched. Shown so nobody mistakes old data for live (spec F08 stale state).
  final DateTime? updatedAt;

  FamilyOverview stamped(DateTime at) => FamilyOverview(
    id: id,
    name: name,
    sosToday: sosToday,
    members: members,
    updatedAt: at,
  );

  int get total => members.length;

  /// Overdue people, the most overdue first. This is the order the dashboard and the list use.
  List<FamilyMember> get overdueSorted => [
    for (final m in members)
      if (m.status == MemberStatus.overdue) m,
  ]..sort((a, b) => b.overdueMinutes.compareTo(a.overdueMinutes));

  FamilyMember? get worst => overdueSorted.firstOrNull;

  int get confirmed =>
      members.where((m) => m.status == MemberStatus.confirmed).length;
  int get pending =>
      members.where((m) => m.status == MemberStatus.pending).length;
  int get overdue =>
      members.where((m) => m.status == MemberStatus.overdue).length;
  FamilyMember? member(String id) =>
      members.where((m) => m.id == id).firstOrNull;
  FamilyOverview withMember(FamilyMember m) => FamilyOverview(
    id: id,
    name: name,
    sosToday: sosToday,
    updatedAt: updatedAt,
    members: [for (final x in members) x.id == m.id ? m : x],
  );
}

/// A family the user belongs to (D04).
class FamilyRef {
  const FamilyRef(this.id, this.name, this.roleLabel, this.memberCount);
  final String id;
  final String name;
  final String roleLabel;
  final int memberCount;
}

abstract interface class FamilyRepository {
  Future<Result<List<FamilyRef>>> families();
  Future<Result<FamilyOverview>> overview(String familyId);
  Future<Result<DateTime>> remind(String familyId, String memberId);
}

class RemindParams {
  const RemindParams(this.familyId, this.memberId);
  final String familyId;
  final String memberId;
}

class RemindMember implements UseCase<RemindParams, DateTime> {
  const RemindMember(this._repo);
  final FamilyRepository _repo;
  @override
  Future<Result<DateTime>> call(RemindParams p) =>
      _repo.remind(p.familyId, p.memberId);
}

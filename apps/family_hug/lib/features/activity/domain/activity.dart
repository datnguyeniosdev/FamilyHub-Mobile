import 'package:core/core.dart';

enum EventKind {
  confirmed,
  reminderSent,
  overdue,
  sosSent,
  sosAcknowledged,
  joined,

  /// Unscheduled "I'm OK / I'm home" from Standard Home or a widget (spec F07). Never completes a schedule.
  quickConfirmed,
}

/// Who acknowledged an SOS and when (server time). Drives the "received / read" receipts (BR-05).
class Ack {
  const Ack(this.memberId, this.at);
  final String memberId;
  final DateTime at;
}

/// One thing that happened in a family. [at] is always server time.
class ActivityEvent {
  const ActivityEvent({
    required this.id,
    required this.familyId,
    required this.memberId,
    required this.kind,
    required this.at,
    this.read = false,
    this.acks = const [],
    this.refId,
    this.note,
  });
  final String id;
  final String familyId;
  final String memberId;
  final EventKind kind;
  final DateTime at;
  final bool read;
  final List<Ack> acks;

  /// For [EventKind.sosAcknowledged]: the SOS event it refers to.
  final String? refId;

  /// For [EventKind.quickConfirmed]: the template that was sent.
  final String? note;

  ActivityEvent copyWith({bool? read, List<Ack>? acks}) => ActivityEvent(
    id: id,
    familyId: familyId,
    memberId: memberId,
    kind: kind,
    at: at,
    read: read ?? this.read,
    acks: acks ?? this.acks,
    refId: refId,
    note: note,
  );
}

abstract interface class ActivityRepository {
  Future<Result<List<ActivityEvent>>> all(String familyId);
  Future<Result<ActivityEvent>> add(ActivityEvent e);
  Future<Result<void>> markRead(List<String> ids);
  Future<Result<ActivityEvent>> acknowledge(String eventId, String memberId);
}

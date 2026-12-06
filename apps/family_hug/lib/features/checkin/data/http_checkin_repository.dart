import 'package:core/core.dart';

import '../../../shared/api/api_client.dart';
import '../../../shared/api/server_kinds.dart';
import '../../schedules/domain/schedules.dart';
import '../domain/occurrence.dart';
import '../domain/ports.dart';

/// Check-in against the server (POST /v1/member/checkins). Works with a paired member session token.
class HttpCheckInRepository implements CheckInRepository {
  HttpCheckInRepository(this._api);
  final ApiClient _api;

  @override
  Future<Result<Occurrence>> fetch(String occurrenceId) => guard(() async {
    final j = (await _api.get('/member/occurrences/$occurrenceId'))!;
    final kind = kindForServerType(j['type'] as String);
    final title = j['title'] as String?;
    final scheduled = DateTime.parse(j['scheduled_at'] as String).toLocal();
    final confirmed = j['confirmed_at'] == null
        ? null
        : DateTime.parse(j['confirmed_at'] as String).toLocal();
    final status = switch (j['state'] as String) {
      'scheduled' => OccurrenceStatus.notDue,
      'pending' || 'overdue' =>
        OccurrenceStatus.pending, // overdue can still be confirmed (late)
      'confirmed' || 'late_confirmed' => OccurrenceStatus.confirmed,
      'expired' => OccurrenceStatus.expired,
      _ => OccurrenceStatus.cancelled, // cancelled, skipped
    };
    return Occurrence(
      id: j['id'] as String,
      question: kind == CheckKind.custom && title != null
          ? title
          : kind.question,
      actionLabel: kind.action,
      recipients: [
        for (final r in (j['recipients'] as List? ?? const [])) r as String,
      ],
      status: status,
      confirmedAt: confirmed,
      dueLabel: status == OccurrenceStatus.notDue ? _hhmm(scheduled) : null,
      icon: kind.icon,
    );
  });

  /// The occurrence id is already a UUID and one occurrence has exactly one logical confirmation, so it doubles as
  /// Idempotency-Key and client_event_id: every retry (offline outbox, widget + app race) is the same request.
  /// Returns the SERVER accepted time, never the device clock.
  @override
  Future<Result<DateTime>> confirm(String occurrenceId) => guard(() async {
    final r = (await _api.post(
      '/member/checkins',
      headers: {'Idempotency-Key': occurrenceId},
      body: {
        'occurrence_id': occurrenceId,
        'client_event_id': occurrenceId,
        'source': 'app',
      },
    ))!;
    return DateTime.parse(r['accepted_at'] as String).toLocal();
  });

  static String _hhmm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

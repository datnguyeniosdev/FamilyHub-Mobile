import 'package:core/core.dart';

import 'occurrence.dart';
import 'ports.dart';

sealed class ConfirmOutcome {
  const ConfirmOutcome();
}

final class Confirmed extends ConfirmOutcome {
  const Confirmed(this.at);
  final DateTime at;
}

/// Server already had it (from widget, notification or an earlier retry).
final class AlreadyConfirmed extends ConfirmOutcome {
  const AlreadyConfirmed(this.at);
  final DateTime at;
}

/// Not delivered yet. Will sync later. Must NOT be shown as success (BR-04).
final class Queued extends ConfirmOutcome {
  const Queued();
}

final class ExpiredOutcome extends ConfirmOutcome {
  const ExpiredOutcome();
}

/// One tap. Reconciles with the server before giving up on a timeout (spec section 03).
class ConfirmOccurrence implements UseCase<String, ConfirmOutcome> {
  const ConfirmOccurrence(this._repo, this._outbox);
  final CheckInRepository _repo;
  final ConfirmationOutbox _outbox;

  @override
  Future<Result<ConfirmOutcome>> call(String id) async {
    final r = await _repo.confirm(id);
    return switch (r) {
      Ok(:final value) => Ok(Confirmed(value)),
      Err(failure: ExpiredFailure()) => const Ok(ExpiredOutcome()),
      Err(failure: NetworkFailure()) => await _reconcile(id),
      Err(:final failure) => Err(failure),
    };
  }

  Future<Result<ConfirmOutcome>> _reconcile(String id) async {
    final check = await _repo.fetch(id);
    final o = check.valueOrNull;
    if (o != null &&
        o.status == OccurrenceStatus.confirmed &&
        o.confirmedAt != null) {
      return Ok(AlreadyConfirmed(o.confirmedAt!));
    }
    await _outbox.add(id);
    return const Ok(Queued());
  }
}

/// Runs when connectivity returns. Returns how many confirmations were delivered.
class SyncOutbox implements UseCase<NoParams, int> {
  const SyncOutbox(this._repo, this._outbox);
  final CheckInRepository _repo;
  final ConfirmationOutbox _outbox;

  @override
  Future<Result<int>> call(NoParams _) async {
    var sent = 0;
    for (final id in await _outbox.all()) {
      final r = await _repo.confirm(id);
      if (r.isOk || r.failureOrNull is ExpiredFailure) {
        await _outbox.remove(id);
        if (r.isOk) sent++;
      }
    }
    return Ok(sent);
  }
}

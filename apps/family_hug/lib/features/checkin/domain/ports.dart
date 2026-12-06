import 'package:core/core.dart';

import 'occurrence.dart';

abstract interface class CheckInRepository {
  Future<Result<Occurrence>> fetch(String occurrenceId);

  /// Idempotent on the server. Returns the server receive time.
  Future<Result<DateTime>> confirm(String occurrenceId);
}

/// Confirmations that could not reach the server yet. Retried with the SAME occurrence id.
abstract interface class ConfirmationOutbox {
  Future<void> add(String occurrenceId);
  Future<List<String>> all();
  Future<void> remove(String occurrenceId);
}

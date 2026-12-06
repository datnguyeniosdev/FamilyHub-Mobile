/// Domain-level errors. Data layers map exceptions to these; UI never sees raw exceptions.
sealed class Failure {
  const Failure(this.message);
  final String message;
  @override
  String toString() => '$runtimeType($message)';
}

/// No connectivity or timeout. Safe to queue and retry.
final class NetworkFailure extends Failure {
  const NetworkFailure([super.message = 'network']);
}

final class ServerFailure extends Failure {
  const ServerFailure([super.message = 'server']);
}

final class ValidationFailure extends Failure {
  const ValidationFailure(super.message);
}

final class PermissionFailure extends Failure {
  const PermissionFailure([super.message = 'permission']);
}

final class NotFoundFailure extends Failure {
  const NotFoundFailure([super.message = 'not_found']);
}

/// The occurrence or invite is no longer valid (BR-03).
final class ExpiredFailure extends Failure {
  const ExpiredFailure([super.message = 'expired']);
}

final class UnknownFailure extends Failure {
  const UnknownFailure([super.message = 'unknown']);
}

/// The current plan does not allow this (free plan: 1 family, 2 managed members per family). The app offers the upgrade.
/// [limit] is 'members' or 'families'; [max] and [used] come from the server.
final class PlanLimitFailure extends Failure {
  const PlanLimitFailure(this.limit, {this.max, this.used}) : super('plan_limit');
  final String limit;
  final int? max;
  final int? used;
}

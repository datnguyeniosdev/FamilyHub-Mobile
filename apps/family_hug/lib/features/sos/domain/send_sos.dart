import 'package:core/core.dart';

/// BR-05: accepted by server != delivered to device != read by a relative. Only the first is known here.
class SosReceipt {
  const SosReceipt(this.id, this.receivedAt);
  final String id;
  final DateTime receivedAt;
}

abstract interface class SosRepository {
  Future<Result<SosReceipt>> send();
}

/// ONE tap sends. There is deliberately no confirm step (product decision).
class SendSos implements UseCase<NoParams, SosReceipt> {
  const SendSos(this._repo);
  final SosRepository _repo;
  @override
  Future<Result<SosReceipt>> call(NoParams p) => _repo.send();
}

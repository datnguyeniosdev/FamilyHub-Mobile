import 'package:core/core.dart';

import '../domain/send_sos.dart';

class InMemorySosRepository implements SosRepository {
  InMemorySosRepository(this._clock);
  final Clock _clock;
  bool offline = false;

  @override
  Future<Result<SosReceipt>> send() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    return offline
        ? const Err(NetworkFailure())
        : Ok(SosReceipt('sos-1', _clock.now()));
  }
}

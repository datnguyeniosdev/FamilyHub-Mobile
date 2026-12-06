import 'dart:math';

import 'package:core/core.dart';

import '../../../shared/api/api_client.dart';
import '../domain/send_sos.dart';
import '../domain/sos_status.dart';

/// "Cần giúp" against the server. One tap = one request with a fresh client_event_id; the server collapses repeats onto
/// the member's open request. A receipt means ACCEPTED by the server, not delivered or seen (BR-05).
class HttpSosRepository implements SosRepository, SosStatusSource {
  HttpSosRepository(this._api, {Random? random})
    : _random = random ?? Random.secure();
  final ApiClient _api;
  final Random _random;

  @override
  Future<Result<SosReceipt>> send() => guard(() async {
    final r = (await _api.post(
      '/emergency/requests',
      body: {'client_event_id': _uuid4()},
    ))!;
    return SosReceipt(
      r['id'] as String,
      DateTime.parse(r['created_at'] as String).toLocal(),
    );
  });

  String _uuid4() {
    final b = List<int>.generate(16, (_) => _random.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  @override
  Future<Result<SosStatus>> status(String requestId) => guard(() async {
    final j = (await _api.get('/emergency/requests/$requestId'))!;
    return SosStatus(
      state: j['state'] as String,
      tier: (j['tier'] as num?)?.toInt() ?? 1,
      attempt: (j['attempt'] as num?)?.toInt() ?? 1,
      unanswered: j['unanswered_at'] != null,
    );
  });
}

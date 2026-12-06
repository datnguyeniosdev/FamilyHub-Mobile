import 'package:core/core.dart';

/// Where an SOS request stands, as the server reports it. Used for the honest status line under the SOS button:
/// accepted by the server != delivered != read, and "acknowledged" never means help is on the way (BR-05).
class SosStatus {
  const SosStatus({
    required this.state,
    required this.tier,
    required this.attempt,
    this.unanswered = false,
  });

  /// active | acknowledged | resolved | cancelled
  final String state;

  /// 1 = family, 2 = nearby helpers.
  final int tier;
  final int attempt;

  /// Every channel was used and nobody acknowledged: tell the person to call directly.
  final bool unanswered;

  bool get open => state == 'active' || state == 'acknowledged';

  /// Show the "call directly / 115" action (the user taps it; the app never dials by itself).
  bool get suggestCall => unanswered && state == 'active';

  String get label {
    switch (state) {
      case 'acknowledged':
        return 'Có người đã nhận tin';
      case 'cancelled':
        return 'Đã hủy';
      case 'resolved':
        return 'Đã xử lý xong';
    }
    if (unanswered) return 'Chưa ai nhận tin. Hãy gọi trực tiếp hoặc gọi 115';
    if (tier == 2) return 'Đã báo người hỗ trợ gần';
    return switch (attempt) {
      1 => 'Đã gửi cho người thân',
      2 => 'Đã gửi lần 2, chưa ai nhận tin',
      _ => 'Đã gửi lần 3, chưa ai nhận tin',
    };
  }
}

/// Optional capability of an SOS repository: ask the server how the request is going.
abstract interface class SosStatusSource {
  Future<Result<SosStatus>> status(String requestId);
}

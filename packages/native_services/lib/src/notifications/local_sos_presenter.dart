import 'sos_notification_port.dart';
import 'sos_thread.dart';

/// Draws SOS alerts with local notifications. Texts carry no names or addresses: the lock screen is public, and the details
/// (who, where) are shown by the app after the tap. A cancellation replaces the alert silently (same notification id).
class LocalSosPresenter implements SosAlertPresenter {
  const LocalSosPresenter(this._port);
  final SosNotificationPort _port;

  @override
  Future<void> showAlert({required int notificationId, required String requestId, required bool helper}) => _port.showSosAlert(
    id: notificationId,
    requestId: requestId,
    helper: helper,
    title: helper ? 'Có người cần giúp gần bạn' : 'Có người cần giúp',
    body: helper
        ? 'Một gia đình nhờ bạn là người hỗ trợ gần. Mở để xem ai cần giúp và xác nhận.'
        : 'Một người thân vừa gửi yêu cầu giúp đỡ. Mở để xem và xác nhận đã nhận tin.',
  );

  @override
  Future<void> showCancelled({required int notificationId}) => _port.showSosCancelled(
    id: notificationId,
    title: 'Yêu cầu giúp đã được hủy',
    body: 'Không cần giúp nữa. Bạn không cần làm gì thêm.',
  );
}


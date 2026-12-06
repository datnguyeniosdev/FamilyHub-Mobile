import 'package:core/core.dart';
import 'package:design_system/design_system.dart' hide Text;
import 'package:family_hug/app/providers.dart';
import 'package:family_hug/features/checkin/data/in_memory_checkin_repository.dart';
import 'package:family_hug/features/checkin/domain/ports.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:family_hug/shared/phone_dialer.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

class _Dialer implements PhoneDialer {
  final dialed = <String>[];
  @override
  Future<bool> dial(String number) async {
    dialed.add(number);
    return true;
  }
}

class _Box implements ConfirmationOutbox {
  @override
  Future<void> add(String id) async {}
  @override
  Future<List<String>> all() async => [];
  @override
  Future<void> remove(String id) async {}
}

const _member = Session(role: UserRole.member, mode: AppThemeMode.standard);

void main() {
  testWidgets('J01 calls 115 and relatives through the dialer, one tap each', (
    t,
  ) async {
    final d = _Dialer();
    await openApp(
      t,
      session: _member,
      route: '/emergency',
      overrides: [dialerProvider.overrideWithValue(d)],
    );
    expect(find.text('Gọi 115'), findsOneWidget);
    await tapText(t, 'Gọi 115');
    await tapText(t, 'Hà');
    expect(d.dialed, ['115', '0901234569']);
    // A call never claims it connected.
    expect(find.textContaining('đã kết nối'), findsNothing);
  });

  testWidgets('J01 ask for help is one tap, in place, on the same screen', (
    t,
  ) async {
    final h = await openApp(t, session: _member, route: '/emergency');
    await tapText(t, 'Cần giúp');
    expect(h.path, '/emergency');
    expect(find.text('Đã báo gia đình'), findsOneWidget);
    expect(find.textContaining('lúc'), findsWidgets);
    // No false assurance: nobody has acknowledged yet.
    expect(find.textContaining('Chưa ai xác nhận'), findsOneWidget);
  });

  testWidgets('J01 is reachable from Cài đặt', (t) async {
    final h = await openApp(t, session: _member, route: '/profile');
    await tapText(t, 'Trợ giúp khẩn cấp');
    expect(h.path, '/emergency');
  });

  testWidgets(
    'offline banner: waiting check-in is said plainly, and it is not success',
    (t) async {
      final repo = InMemoryCheckInRepository(
        const SystemClock(),
        latency: Duration.zero,
      )..offline = true;
      await openApp(
        t,
        session: const Session(
          role: UserRole.member,
          mode: AppThemeMode.senior,
        ),
        overrides: [
          checkInRepositoryProvider.overrideWithValue(repo),
          outboxProvider.overrideWithValue(_Box()),
        ],
      );
      expect(
        find.textContaining('Chưa gửi tới gia đình'),
        findsNothing,
      ); // nothing yet
      await tapText(t, 'Tôi vẫn khỏe');
      expect(find.textContaining('Sẽ tự gửi lại khi có mạng'), findsOneWidget);
      expect(find.text('Đã xác nhận'), findsNothing);
    },
  );
}

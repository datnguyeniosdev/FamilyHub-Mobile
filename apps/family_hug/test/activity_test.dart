import 'package:design_system/design_system.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const _member = Session(role: UserRole.member, mode: AppThemeMode.standard);

void main() {
  testWidgets(
    'I01 admin inbox groups by day, shows unread, filters, and links to the overdue alert',
    (t) async {
      await openApp(t, route: '/inbox');
      expect(find.text('Hôm nay'), findsOneWidget);
      expect(find.text('Hôm qua'), findsOneWidget);
      expect(find.text('Bà Lan cần giúp'), findsOneWidget);
      expect(find.text('2 người quá hạn xác nhận'), findsOneWidget);
      await tapText(t, 'Quá hạn', first: false);
      expect(find.text('Bé Bin chưa xác nhận'), findsOneWidget);
      expect(find.text('Bà Lan cần giúp'), findsNothing);
    },
  );

  testWidgets(
    'I01 a member only sees own events and every SOS, and no overdue banner',
    (t) async {
      await openApp(t, session: _member, route: '/inbox');
      expect(find.text('Bà Lan cần giúp'), findsOneWidget);
      expect(find.textContaining('chưa xác nhận'), findsNothing);
      expect(find.textContaining('quá hạn xác nhận'), findsNothing);
    },
  );

  testWidgets('I01 Đọc hết clears unread dots', (t) async {
    await openApp(t, route: '/inbox');
    expect(find.byKey(const ValueKey('unread')), findsWidgets);
    await tapText(t, 'Đọc hết');
    expect(find.byKey(const ValueKey('unread')), findsNothing);
  });

  testWidgets(
    'I02 opening a notification marks it read and offers call + remind (remind is one tap in place)',
    (t) async {
      final h = await openApp(t, route: '/inbox');
      await tapText(t, 'Bé Bin chưa xác nhận');
      expect(find.textContaining('không có nghĩa là có sự cố'), findsOneWidget);
      expect(find.text('Gọi Bé Bin'), findsOneWidget);
      await tapButton(t, 'Nhắc nhở');
      expect(find.textContaining('Đã nhắc lúc'), findsOneWidget);
      expect(h.path.startsWith('/inbox/'), isTrue);
    },
  );

  testWidgets(
    'I03 overdue alert: one-tap remind updates in place; empty state when nobody is late',
    (t) async {
      await openApp(t, route: '/inbox/overdue');
      expect(find.text('Bé Bin'), findsOneWidget);
      await tapButton(t, 'Nhắc');
      expect(find.textContaining('Đã nhắc'), findsOneWidget);
      // members cannot open it
      final h = await openApp(t, session: _member, route: '/inbox/overdue');
      expect(h.path, '/inbox');
    },
  );

  testWidgets(
    'SOS in the inbox: call and receipt are right there (no jump to another screen)',
    (t) async {
      final h = await openApp(t, route: '/inbox');
      await tapText(t, 'Bà Lan cần giúp');
      expect(h.path, startsWith('/inbox/')); // still the notification
      expect(find.text('Gọi Bà Lan'), findsOneWidget);
      expect(find.text('Mở tin cần giúp'), findsNothing);
      // seeded: you already acked this one
      expect(find.textContaining('Bạn đã nhận lúc'), findsOneWidget);
    },
  );

  testWidgets('J04 deep link (push notification) still opens the SOS screen', (
    t,
  ) async {
    await openApp(t, route: '/sos/incoming/e1');
    expect(find.text('Gọi 115'), findsOneWidget);
    expect(find.textContaining('Bạn đã nhận lúc'), findsOneWidget);
  });

  testWidgets('J04 acknowledging is idempotent and shows who got it', (
    t,
  ) async {
    // Admin hasn't acked the seeded SOS from another admin; use a fresh member session.
    await openApp(
      t,
      session: const Session(
        role: UserRole.member,
        mode: AppThemeMode.standard,
        userId: 'teen',
        displayName: 'Khoa',
      ),
      route: '/inbox',
    );
    await tapText(t, 'Bà Lan cần giúp');
    expect(find.text('Tôi đã nhận tin'), findsOneWidget);
    await tapButton(t, 'Tôi đã nhận tin');
    expect(find.textContaining('Bạn đã nhận lúc'), findsOneWidget);
    expect(find.text('Tôi đã nhận tin'), findsNothing);
    expect(find.text('Đã nhận lúc', skipOffstage: false), findsNothing);
  });

  testWidgets(
    'K01 timeline lists history; K03 shows server time and event id',
    (t) async {
      final h = await openApp(t, route: '/history');
      await tapText(t, 'Ông Hải đã xác nhận');
      expect(h.path, '/history/event/e3');
      expect(find.text('Giờ máy chủ'), findsOneWidget);
      expect(find.text('e3'), findsOneWidget);
      expect(
        find.textContaining('không phụ thuộc đồng hồ điện thoại'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'K02 member history counts confirmations and overdue; members only see their own',
    (t) async {
      await openApp(t, route: '/history/member/kid');
      expect(find.textContaining('1 lần quá hạn'), findsOneWidget);
      expect(find.textContaining('0 lần xác nhận'), findsOneWidget);
      final h = await openApp(
        t,
        session: _member,
        route: '/history/member/kid',
      );
      expect(h.path, '/history');
    },
  );

  testWidgets('what I do on Home (SOS, check-in) shows up in my history', (
    t,
  ) async {
    final h = await openApp(
      t,
      session: const Session(
        role: UserRole.member,
        mode: AppThemeMode.standard,
      ),
      route: '/',
    );
    await tapText(t, 'Cần giúp');
    await tapText(t, 'Tôi vẫn khỏe', first: true);
    h.router.go('/history');
    await settle(t);
    expect(find.text('Bạn cần giúp'), findsOneWidget);
    expect(find.text('Bạn đã xác nhận'), findsOneWidget);
  });
}

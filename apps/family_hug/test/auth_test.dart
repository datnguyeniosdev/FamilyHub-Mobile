import 'package:design_system/design_system.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const _out = Session(
  role: UserRole.member,
  mode: AppThemeMode.standard,
  signedIn: false,
  hasFamily: false,
);

void main() {
  testWidgets('A01 signed-out users start at splash, then onboarding (A02)', (
    t,
  ) async {
    final h = await openApp(t, session: _out, rounds: 0);
    expect(h.path, '/splash');
    await settle(t, rounds: 3);
    expect(h.path, '/onboarding/1');
    expect(find.text('Cả nhà trong một nhóm'), findsOneWidget);
  });

  testWidgets(
    'A02-A04 onboarding goes through 3 pages and Bỏ qua jumps to welcome',
    (t) async {
      final h = await openApp(t, session: _out, route: '/onboarding/1');
      await tapText(t, 'Tiếp tục');
      expect(find.text('Một chạm là xong'), findsOneWidget);
      await tapText(t, 'Tiếp tục');
      expect(find.text('Cần giúp, chạm một lần'), findsOneWidget);
      await tapText(t, 'Bắt đầu');
      expect(h.path, '/auth/welcome');
      final h2 = await openApp(t, session: _out, route: '/onboarding/2');
      await tapText(t, 'Bỏ qua');
      expect(h2.path, '/auth/welcome');
    },
  );

  testWidgets('B01 welcome offers register and login', (t) async {
    await openApp(t, session: _out, route: '/auth/welcome');
    expect(find.text('Tạo tài khoản'), findsOneWidget);
    expect(find.text('Tôi đã có tài khoản'), findsOneWidget);
  });

  testWidgets('B02 register validates every field inline before sending', (
    t,
  ) async {
    final h = await openApp(t, session: _out, route: '/auth/register');
    await tapButton(t, 'Tạo tài khoản');
    expect(find.textContaining('ít nhất 2 ký tự'), findsOneWidget);
    expect(find.textContaining('email hoặc số điện thoại'), findsOneWidget);
    expect(find.textContaining('ít nhất 8 ký tự'), findsOneWidget);
    expect(h.session.signedIn, isFalse);
  });

  testWidgets('B02 register success signs in; new account has no family yet', (
    t,
  ) async {
    final h = await openApp(t, session: _out, route: '/auth/register');
    await typeInto(t, 'Tên của bạn', 'Lan Anh');
    await typeInto(t, 'Email hoặc số điện thoại', 'lan@example.com');
    await typeInto(t, 'Mật khẩu', 'secret12');
    await tapButton(t, 'Tạo tài khoản');
    expect(h.session.signedIn, isTrue);
    expect(h.session.hasFamily, isFalse);
    expect(h.session.displayName, 'Lan Anh');
  });

  testWidgets('B03 wrong password shows an inline banner, stays signed out', (
    t,
  ) async {
    final h = await openApp(t, session: _out, route: '/auth/login');
    await typeInto(t, 'Email hoặc số điện thoại', 'ha@familyhug.vn');
    await typeInto(t, 'Mật khẩu', 'nope-nope');
    await tapButton(t, 'Đăng nhập');
    expect(find.textContaining('Sai mật khẩu'), findsOneWidget);
    expect(h.session.signedIn, isFalse);
  });

  testWidgets('B03 unknown account is explained, not a generic error', (
    t,
  ) async {
    await openApp(t, session: _out, route: '/auth/login');
    await typeInto(t, 'Email hoặc số điện thoại', 'ai-do@example.com');
    await typeInto(t, 'Mật khẩu', 'whatever');
    await tapButton(t, 'Đăng nhập');
    expect(find.textContaining('Không tìm thấy tài khoản'), findsOneWidget);
  });

  testWidgets('B03 demo account signs in and lands on Home as admin', (
    t,
  ) async {
    final h = await openApp(t, session: _out, route: '/auth/login');
    await typeInto(t, 'Email hoặc số điện thoại', 'ha@familyhug.vn');
    await typeInto(t, 'Mật khẩu', 'familyhug');
    await tapButton(t, 'Đăng nhập');
    expect(h.session.signedIn && h.session.hasFamily, isTrue);
    expect(h.session.role, UserRole.admin);
    expect(h.path, '/');
  });

  testWidgets(
    'B04 reset gives the same answer for any account (no account enumeration)',
    (t) async {
      await openApp(t, session: _out, route: '/auth/reset');
      await typeInto(
        t,
        'Email hoặc số điện thoại',
        'khong-ton-tai@example.com',
      );
      await tapButton(t, 'Gửi hướng dẫn');
      expect(find.textContaining('Nếu tài khoản tồn tại'), findsOneWidget);
    },
  );

  testWidgets('signed-out users can never reach app routes', (t) async {
    for (final r in ['/', '/admin/pending', '/profile']) {
      final h = await openApp(t, session: _out, route: r, rounds: 0);
      expect(h.path, '/splash');
      await settle(t, rounds: 3); // let the splash timer finish
    }
  });
}

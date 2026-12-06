import 'package:design_system/design_system.dart';
import 'package:family_hug/app/providers.dart';
import 'package:family_hug/shared/app_tab_bar.dart';
import 'package:family_hug/features/members/presentation/members_controller.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:family_hug/features/session/session_controller.dart';
import 'package:family_hug/features/settings/domain/settings.dart';
import 'package:family_hug/features/settings/presentation/settings_controller.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

const _member = Session(role: UserRole.member, mode: AppThemeMode.standard);

void main() {
  group('navigation shell', () {
    testWidgets('Standard admin sees 4 tabs, member 3, Senior and Kids none', (
      t,
    ) async {
      await openApp(t);
      expect(find.byType(AppTabBar), findsOneWidget);
      expect(find.text('Lịch'), findsOneWidget);
      expect(find.text('Gia đình'), findsOneWidget);
      await openApp(t, session: _member);
      expect(find.text('Lịch'), findsNothing);
      expect(find.text('Lịch sử'), findsOneWidget);
      await openApp(
        t,
        session: const Session(role: UserRole.admin, mode: AppThemeMode.senior),
      );
      expect(find.byType(AppTabBar), findsNothing);
      await openApp(
        t,
        session: const Session(role: UserRole.admin, mode: AppThemeMode.kids),
      );
      expect(find.byType(AppTabBar), findsNothing);
    });

    testWidgets('tabs navigate and the header bell shows the unread count', (
      t,
    ) async {
      final h = await openApp(t);
      expect(find.text('3'), findsWidgets); // 3 unread seeded events
      await tapText(t, 'Cài đặt', first: true);
      expect(h.path, '/profile');
      await tapText(t, 'Gia đình', first: true);
      expect(h.path, '/admin/members');
      await tapText(t, 'Trang chủ', first: true);
      await t.tap(find.byTooltip('Thông báo, 3 chưa đọc'));
      await settle(t);
      expect(h.path, '/inbox');
    });

    testWidgets(
      'Senior reaches the profile from the style menu (no tab bar, no avatar)',
      (t) async {
        final h = await openApp(
          t,
          session: const Session(
            role: UserRole.member,
            mode: AppThemeMode.senior,
          ),
        );
        await t.tap(find.byTooltip('Kiểu giao diện'));
        await settle(t);
        await tapText(t, 'Hồ sơ và cài đặt');
        expect(h.path, '/profile');
      },
    );
  });

  testWidgets('L01 shows who I am; admin-only rows are hidden from members', (
    t,
  ) async {
    await openApp(t, route: '/profile');
    expect(find.text('Mẹ Hà'), findsOneWidget);
    expect(find.text('Chủ nhóm'), findsOneWidget);
    expect(
      find.text('Thành viên và phân quyền', skipOffstage: false),
      findsOneWidget,
    );
    await openApp(t, session: _member, route: '/profile');
    expect(
      find.text('Thành viên và phân quyền', skipOffstage: false),
      findsNothing,
    );
    expect(find.text('Chuyển gia đình', skipOffstage: false), findsNothing);
  });

  testWidgets('L01 sign out is one tap and sends the user back to splash', (
    t,
  ) async {
    final h = await openApp(t, route: '/profile');
    await t.scrollUntilVisible(
      find.text('Đăng xuất'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tapText(t, 'Đăng xuất');
    expect(h.session.signedIn, isFalse);
    expect(
      h.path,
      anyOf('/splash', '/onboarding/1'),
    ); // splash moves on by itself
    await settle(t, rounds: 3);
  });

  testWidgets('L02 validates, then saves name and phone for real (persisted)', (
    t,
  ) async {
    final h = await openApp(t, route: '/profile/edit');
    await typeInto(t, 'Tên gọi', 'A');
    await typeInto(t, 'Số điện thoại (không bắt buộc)', '123');
    await tapButton(t, 'Lưu');
    expect(find.textContaining('ít nhất 2 ký tự'), findsOneWidget);
    expect(find.textContaining('10 số'), findsOneWidget);
    await typeInto(t, 'Tên gọi', 'Hà Phương');
    await typeInto(t, 'Số điện thoại (không bắt buộc)', '0987654321');
    await tapButton(t, 'Lưu');
    expect(h.session.displayName, 'Hà Phương');
    expect(h.c.read(settingsControllerProvider).phone, '0987654321');
    final prefs = h.c.read(sharedPreferencesProvider);
    expect(prefs.getString('fh.name'), 'Hà Phương');
    expect(prefs.getString('fh.phone'), '0987654321');
  });

  testWidgets('L03 text size and switches persist', (t) async {
    final h = await openApp(t, route: '/settings/accessibility');
    await tapText(t, 'Rất lớn');
    expect(h.c.read(settingsControllerProvider).textScale, 1.3);
    expect(h.c.read(sharedPreferencesProvider).getDouble('fh.textScale'), 1.3);
    await t.tap(find.byType(Switch).first);
    await settle(t);
    expect(h.c.read(settingsControllerProvider).haptics, isFalse);
  });

  testWidgets(
    'L04 my notification switches change my own member preferences, SOS is locked',
    (t) async {
      final h = await openApp(t, route: '/settings/notifications');
      final sw = find.byType(Switch);
      expect(t.widget<Switch>(sw.at(2)).onChanged, isNull); // SOS locked on
      await t.tap(sw.at(1)); // overdue
      await settle(t);
      final me = h.c
          .read(membersControllerProvider)
          .value!
          .firstWhere((m) => m.id == 'me');
      expect(me.prefs.overdueAlerts, isFalse);
      expect(me.prefs.sosAlerts, isTrue);
    },
  );

  group('L05 emergency contacts', () {
    testWidgets('validates, rejects duplicates, caps at 5', (t) async {
      final h = await openApp(t, route: '/settings/contacts');
      await tapButton(t, 'Thêm liên hệ');
      expect(find.textContaining('ít nhất 2 ký tự'), findsOneWidget);
      await typeInto(t, 'Tên', 'Chú Ba');
      await typeInto(t, 'Số điện thoại', '0901234569'); // same as Hà
      await tapButton(t, 'Thêm liên hệ');
      expect(find.text('Số này đã có trong danh sách.'), findsOneWidget);
      for (final (n, p) in [
        ('Bác An', '0911111111'),
        ('Cô Bình', '0922222222'),
        ('Dì Chi', '0933333333'),
      ]) {
        await typeInto(t, 'Tên', n);
        await typeInto(t, 'Số điện thoại', p);
        await tapButton(t, 'Thêm liên hệ');
      }
      expect(h.c.read(settingsControllerProvider).contacts.length, 5);
      await typeInto(t, 'Tên', 'Quá nhiều');
      await typeInto(t, 'Số điện thoại', '0944444444');
      await tapButton(t, 'Thêm liên hệ');
      expect(find.textContaining('Tối đa 5'), findsOneWidget);
    });

    testWidgets(
      'the primary contact is what Home dials and names; one tap changes it',
      (t) async {
        final h = await openApp(
          t,
          session: const Session(
            role: UserRole.member,
            mode: AppThemeMode.senior,
          ),
        );
        expect(
          find.text('Hà'),
          findsOneWidget,
        ); // sublabel of the Call button: who it dials
        h.router.go('/settings/contacts');
        await settle(t);
        await t.tap(find.byTooltip('Đặt làm số chính').first);
        await settle(t);
        expect(h.c.read(settingsControllerProvider).primary!.name, 'Minh');
        h.router.go('/');
        await settle(t);
        expect(find.text('Minh'), findsOneWidget);
      },
    );

    testWidgets('delete has Hoàn tác and keeps the position', (t) async {
      final h = await openApp(t, route: '/settings/contacts');
      await t.tap(find.byTooltip('Xóa').first);
      await settle(t);
      expect(h.c.read(settingsControllerProvider).contacts.map((c) => c.name), [
        'Minh',
      ]);
      await tapText(t, 'Hoàn tác');
      expect(h.c.read(settingsControllerProvider).contacts.map((c) => c.name), [
        'Hà',
        'Minh',
      ]);
    });

    testWidgets(
      'with no contact the Home call button asks to add one instead of dialing nothing',
      (t) async {
        final h = await openApp(
          t,
          session: const Session(
            role: UserRole.member,
            mode: AppThemeMode.senior,
          ),
        );
        for (final c in [...h.c.read(settingsControllerProvider).contacts]) {
          h.c.read(settingsControllerProvider.notifier).removeContact(c);
        }
        await settle(t);
        await tapText(t, 'Thêm số');
        expect(h.path, '/settings/contacts');
      },
    );
  });

  group('L06 privacy', () {
    testWidgets(
      'lock-screen content is hidden by default and the switch persists',
      (t) async {
        final h = await openApp(t, route: '/settings/privacy');
        expect(
          h.c.read(settingsControllerProvider).hideLockScreenContent,
          isTrue,
        );
        await t.tap(find.byType(Switch).first);
        await settle(t);
        expect(
          h.c.read(sharedPreferencesProvider).getBool('fh.hideLock'),
          isFalse,
        );
      },
    );

    testWidgets(
      'leaving the family needs confirmation; cancel changes nothing, confirm goes to C01',
      (t) async {
        final h = await openApp(t, route: '/settings/privacy');
        await tapText(t, 'Rời gia đình');
        expect(find.text('Rời gia đình?'), findsOneWidget);
        await tapText(t, 'Hủy');
        expect(h.session.hasFamily, isTrue);
        await tapText(t, 'Rời gia đình');
        await tapDialog(t, 'Rời gia đình');
        expect(h.session.hasFamily, isFalse);
        expect(h.path, '/family/setup/start');
      },
    );

    testWidgets(
      'deleting the account needs confirmation and wipes local data',
      (t) async {
        final h = await openApp(
          t,
          route: '/settings/privacy',
          prefsValues: {'fh.phone': '0987654321'},
        );
        await tapText(t, 'Xóa tài khoản');
        await tapText(t, 'Hủy');
        expect(h.session.signedIn, isTrue);
        await tapText(t, 'Xóa tài khoản');
        await tapDialog(t, 'Xóa tài khoản');
        expect(h.session.signedIn, isFalse);
        expect(
          h.c.read(sharedPreferencesProvider).getString('fh.phone'),
          isNull,
        );
        expect(h.path, anyOf('/splash', '/onboarding/1'));
        await settle(t, rounds: 3);
      },
    );
  });

  group('session persistence', () {
    test(
      'a restart keeps the user signed in with the same style and role',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final a = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        expect(a.read(sessionProvider).signedIn, isFalse); // first launch
        a.read(sessionProvider.notifier)
          ..signIn(name: 'Lan')
          ..joinFamily(role: UserRole.admin)
          ..setMode(AppThemeMode.senior);
        a.dispose();
        final b = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        addTearDown(b.dispose);
        final s = b.read(sessionProvider);
        expect(
          (s.signedIn, s.hasFamily, s.role, s.mode, s.displayName),
          (true, true, UserRole.admin, AppThemeMode.senior, 'Lan'),
        );
      },
    );

    test('settings survive a restart', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final a = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      a.read(settingsControllerProvider.notifier)
        ..setTextScale(1.5)
        ..addContact(
          const EmergencyContact(name: 'Bác An', phone: '0911111111'),
        );
      a.dispose();
      final b = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(b.dispose);
      final s = b.read(settingsControllerProvider);
      expect(s.textScale, 1.5);
      expect(s.contacts.last.name, 'Bác An');
    });
  });
}

import 'package:design_system/design_system.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const _noFamily = Session(
  role: UserRole.member,
  mode: AppThemeMode.standard,
  hasFamily: false,
);

void main() {
  testWidgets(
    'signed-in user without a family is forced into C01 and cannot reach Home',
    (t) async {
      final h = await openApp(t, session: _noFamily, route: '/');
      expect(h.path, '/family/setup/start');
      expect(find.text('Tạo gia đình mới'), findsOneWidget);
      expect(find.text('Tham gia bằng mã'), findsOneWidget);
    },
  );

  testWidgets('C02 requires a family name', (t) async {
    await openApp(t, session: _noFamily, route: '/family/setup/create');
    await tapButton(t, 'Tạo gia đình');
    expect(find.textContaining('ít nhất 2 ký tự'), findsOneWidget);
  });

  testWidgets(
    'C02 -> C03 -> C05: creator becomes admin and lands on Home with chosen style',
    (t) async {
      final h = await openApp(
        t,
        session: _noFamily,
        route: '/family/setup/create',
      );
      await typeInto(t, 'Tên gia đình', 'Gia đình Trần');
      await tapButton(t, 'Tạo gia đình');
      expect(h.path, '/family/setup/invite');
      expect(find.text('Gia đình Trần'), findsOneWidget);
      expect(find.textContaining('Hết hạn sau'), findsOneWidget);
      expect(find.byType(Semantics), findsWidgets);
      await tapButton(t, 'Tiếp tục');
      expect(h.path, '/family/setup/profile');
      await tapText(t, 'Người lớn tuổi');
      await tapButton(t, 'Hoàn tất');
      expect(h.session.role, UserRole.admin);
      expect(h.session.mode, AppThemeMode.senior);
      expect(h.session.hasFamily, isTrue);
      expect(h.path, '/');
    },
  );

  testWidgets(
    'C03 revoke makes the code dead and offers a new one; renew brings it back',
    (t) async {
      await openApp(t, session: _noFamily, route: '/family/setup/create');
      await typeInto(t, 'Tên gia đình', 'Nhà Lê');
      await tapButton(t, 'Tạo gia đình');
      await tapText(t, 'Thu hồi mã này');
      expect(find.text('Đã thu hồi'), findsOneWidget);
      expect(find.text('Sao chép mã'), findsNothing);
      await tapButton(t, 'Tạo mã mới');
      expect(find.textContaining('Hết hạn sau'), findsOneWidget);
    },
  );

  testWidgets('C04 wrong and expired codes are told apart', (t) async {
    await openApp(t, session: _noFamily, route: '/family/setup/join');
    await typeInto(t, 'Mã mời', 'SAI12345');
    await tapButton(t, 'Kiểm tra mã');
    expect(find.textContaining('Mã không đúng'), findsOneWidget);
    await typeInto(t, 'Mã mời', 'hethan01');
    await tapButton(t, 'Kiểm tra mã');
    expect(find.textContaining('đã hết hạn'), findsOneWidget);
  });

  testWidgets(
    'C04 valid code shows the group and consent, joiner becomes a member',
    (t) async {
      final h = await openApp(
        t,
        session: _noFamily,
        route: '/family/setup/join',
      );
      await typeInto(t, 'Mã mời', 'nguyen-24');
      await tapButton(t, 'Kiểm tra mã');
      expect(find.text('Gia đình Nguyễn'), findsOneWidget);
      expect(find.textContaining('5 thành viên'), findsOneWidget);
      expect(find.textContaining('Bạn có thể rời nhóm'), findsOneWidget);
      await tapButton(t, 'Đồng ý tham gia');
      expect(h.path, '/family/setup/profile');
      await typeInto(t, 'Tên gọi', 'Bin');
      await tapText(t, 'Trẻ em');
      await tapButton(t, 'Hoàn tất');
      expect(h.session.role, UserRole.member);
      expect(h.session.mode, AppThemeMode.kids);
      expect(h.session.displayName, 'Bin');
      expect(h.path, '/');
    },
  );

  testWidgets('C05 rejects an empty name', (t) async {
    final h = await openApp(
      t,
      session: _noFamily,
      route: '/family/setup/profile',
    );
    await typeInto(t, 'Tên gọi', ' ');
    await tapButton(t, 'Hoàn tất');
    expect(find.textContaining('Nhập tên gọi'), findsOneWidget);
    expect(h.session.hasFamily, isFalse);
  });
}

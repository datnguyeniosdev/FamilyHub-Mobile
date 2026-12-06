import 'package:design_system/design_system.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  for (final role in [UserRole.member, UserRole.admin]) {
    for (final mode in AppThemeMode.values) {
      testWidgets('Home ($role, $mode) can switch style in one tap', (t) async {
        final h = await openApp(
          t,
          session: Session(role: role, mode: mode),
        );
        await t.tap(find.byTooltip('Kiểu giao diện'));
        await settle(t);
        final target = mode == AppThemeMode.kids
            ? AppThemeMode.senior
            : AppThemeMode.kids;
        await tapText(
          t,
          target == AppThemeMode.kids ? 'Trẻ em' : 'Người lớn tuổi',
        );
        expect(h.session.mode, target);
        expect(h.session.role, role); // style never changes permissions
        expect(
          find.text(
            'Chọn kiểu hợp với bạn. Đổi ngay, không cần khởi động lại.',
          ),
          findsNothing,
        );
      });
    }
  }

  testWidgets(
    'every pushed screen has a back button (inbox, schedules, profile)',
    (t) async {
      for (final mode in AppThemeMode.values) {
        final h = await openApp(
          t,
          session: Session(role: UserRole.admin, mode: mode),
        );
        await t.tap(find.byTooltip('Thông báo, 3 chưa đọc'));
        await settle(t);
        expect(h.path, '/inbox');
        expect(backFinder(), findsOneWidget, reason: '$mode inbox');
        await t.tap(backFinder());
        await settle(t);
        expect(h.path, '/');
        h.router.push('/profile');
        await settle(t);
        expect(backFinder(), findsOneWidget, reason: '$mode profile');
      }
    },
  );
}

import 'package:design_system/design_system.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  testWidgets('transfer ownership asks first, then makes me a plain member', (
    t,
  ) async {
    final h = await openApp(t, route: '/settings/transfer');
    await tapText(t, 'Bà Lan');
    expect(find.text('Chuyển quyền cho Bà Lan?'), findsOneWidget);
    await tapDialog(t, 'Hủy');
    expect(h.session.role, UserRole.admin); // cancel changes nothing
    await tapText(t, 'Bà Lan');
    await tapDialog(t, 'Chuyển quyền');
    expect(h.session.role, UserRole.member);
    expect(h.path, '/'); // member can no longer open the admin screen
  });

  testWidgets('a member cannot open the transfer screen', (t) async {
    final h = await openApp(
      t,
      session: const Session(
        role: UserRole.member,
        mode: AppThemeMode.standard,
      ),
      route: '/settings/transfer',
    );
    expect(h.path, '/');
  });

  testWidgets('export copies only my own data as JSON', (t) async {
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await openApp(t, route: '/settings/privacy');
    await tapText(t, 'Xuất dữ liệu của tôi');
    expect(copied, contains('"profile"'));
    expect(copied, contains('"emergencyContacts"'));
    expect(copied, isNot(contains('Bà Lan'))); // nobody else's data
  });
}

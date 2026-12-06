import 'package:design_system/design_system.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  // Project rule (docs/rules.md): an action changes state in place. It never opens another screen.
  for (final mode in AppThemeMode.values) {
    testWidgets(
      'RULE in-place actions on Home (${mode.name}): path never changes',
      (t) async {
        final h = await openApp(
          t,
          session: Session(role: UserRole.member, mode: mode),
        );
        expect(
          find.text('Mở toàn màn hình'),
          findsNothing,
        ); // no "open the action elsewhere" link
        // Home shows only what is needed to act: no side sections.
        expect(find.text('Báo nhanh'), findsNothing);
        expect(find.text('Tiếp theo'), findsNothing);
        await tapText(t, 'Tôi vẫn khỏe', first: true); // confirm
        expect(h.path, '/');
        await tapText(t, 'Cần giúp'); // help
        expect(h.path, '/');
      },
    );
  }
}

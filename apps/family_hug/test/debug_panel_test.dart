import 'package:design_system/design_system.dart';
import 'package:family_hug/app/debug_panel.dart';
import 'package:family_hug/app/providers.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:family_hug/features/session/session_controller.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('debug panel switches style and role', (t) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(c.dispose);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: const MaterialApp(
          home: Stack(fit: StackFit.expand, children: [DebugPanel()]),
        ),
      ),
    );
    await t.tap(find.byIcon(Icons.bug_report_outlined));
    await t.pump();
    await t.tap(find.text('Senior'));
    await t.tap(find.text('viewer'));
    await t.pump();
    expect(c.read(sessionProvider).mode, AppThemeMode.senior);
    expect(c.read(sessionProvider).role, UserRole.viewer);
  });
}

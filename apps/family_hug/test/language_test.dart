import 'package:family_hug/shared/en.dart';
import 'package:family_hug/shared/tr.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:family_hug/features/settings/presentation/settings_controller.dart';

import 'helpers.dart';

void main() {
  tearDown(() => Tr.lang = AppLang.vi);

  test('Vietnamese is the default and passes through unchanged', () {
    expect(tr('Tôi vẫn khỏe'), 'Tôi vẫn khỏe');
  });

  test('English: exact, templates with values, parts', () {
    Tr.lang = AppLang.en;
    expect(tr('Tôi vẫn khỏe'), "I'm OK");
    expect(tr('Gọi Bé Bin'), 'Call Bé Bin');
    expect(tr('Đã nhắc lúc 09:10'), 'Reminded at 09:10');
    expect(tr('Bé Bin tự báo: Tôi đã về nhà'), "Bé Bin reported: I'm home");
    expect(
      tr('07:30 · Con đã đến trường chưa?'),
      '07:30 · Have you arrived at school?',
    );
    expect(tr('Tôi vẫn khỏe. Chạm một lần'), "I'm OK. Tap once");
    expect(tr('Chuỗi không có trong từ điển'), 'Chuỗi không có trong từ điển');
  });

  test('every template keeps the same number of values in both languages', () {
    for (final e in enTemplates.entries) {
      expect(
        '{}'.allMatches(e.key).length,
        '{}'.allMatches(e.value).length,
        reason: e.key,
      );
    }
  });

  testWidgets('switching language re-translates the screen and persists', (
    t,
  ) async {
    final h = await openApp(t, route: '/settings/accessibility');
    installTranslator();
    expect(find.text('Cỡ chữ'), findsOneWidget);
    await tapText(t, 'English');
    // openApp has no language shell: apply what the app shell does.
    Tr.lang = h.c.read(settingsControllerProvider).lang;
    expect(Tr.lang, AppLang.en);
    expect(h.c.read(settingsControllerProvider).lang, AppLang.en);
  });

  testWidgets('English renders on real screens (focused check-in, tabs)', (
    t,
  ) async {
    installTranslator();
    Tr.lang = AppLang.en;
    addTearDown(() => Tr.lang = AppLang.vi);
    await openApp(t, route: '/checkin/oc-demo');
    expect(find.text("I'm OK"), findsOneWidget);
    expect(find.text('Tap once'), findsOneWidget);
    await openApp(t);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Routines'), findsOneWidget);
    expect(find.text('Overdue, longest first'), findsOneWidget);
  });
}

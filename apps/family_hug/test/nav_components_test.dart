import 'package:design_system/design_system.dart' hide Text;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(
  Widget child, {
  AppThemeMode mode = AppThemeMode.standard,
  TextDirection dir = TextDirection.ltr,
  double scale = 1,
}) => MaterialApp(
  theme: buildAppTheme(mode),
  home: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(scale)),
    child: Directionality(
      textDirection: dir,
      child: Scaffold(body: Center(child: child)),
    ),
  ),
);

void main() {
  testWidgets('every role has a label and a touch target of at least 48', (
    t,
  ) async {
    for (final r in NavigationButtonRole.values) {
      await t.pumpWidget(_app(AppNavigationButton(role: r, onPressed: () {})));
      expect(r.defaultLabel, isNotEmpty);
      final size = t.getSize(find.byType(AppNavigationButton));
      expect(size.width, greaterThanOrEqualTo(48), reason: r.name);
      expect(size.height, greaterThanOrEqualTo(48), reason: r.name);
      expect(
        find.bySemanticsLabel(r.defaultLabel),
        findsWidgets,
        reason: r.name,
      );
    }
  });

  testWidgets('Senior targets are at least 64', (t) async {
    await t.pumpWidget(
      _app(
        AppNavigationButton(role: NavigationButtonRole.back, onPressed: () {}),
        mode: AppThemeMode.senior,
      ),
    );
    expect(
      t.getSize(find.byType(AppNavigationButton)).shortestSide,
      greaterThanOrEqualTo(64),
    );
  });

  testWidgets('rapid double tap fires once; disabled and loading never fire', (
    t,
  ) async {
    var n = 0;
    await t.pumpWidget(
      _app(
        AppNavigationButton(
          role: NavigationButtonRole.add,
          onPressed: () => n++,
        ),
      ),
    );
    await t.tap(find.byType(AppNavigationButton));
    await t.tap(find.byType(AppNavigationButton));
    expect(n, 1);
    await t.pumpWidget(
      _app(
        AppNavigationButton(
          role: NavigationButtonRole.add,
          enabled: false,
          onPressed: () => n++,
        ),
      ),
    );
    await t.tap(find.byType(AppNavigationButton));
    await t.pumpWidget(
      _app(
        AppNavigationButton(
          role: NavigationButtonRole.save,
          loading: true,
          onPressed: () => n++,
        ),
      ),
    );
    await t.tap(find.byType(AppNavigationButton));
    expect(n, 1);
  });

  testWidgets('loading keeps the button size', (t) async {
    await t.pumpWidget(
      _app(
        AppNavigationButton(role: NavigationButtonRole.save, onPressed: () {}),
      ),
    );
    final before = t.getSize(find.byType(AppNavigationButton));
    await t.pumpWidget(
      _app(
        AppNavigationButton(
          role: NavigationButtonRole.save,
          loading: true,
          onPressed: () {},
        ),
      ),
    );
    expect(t.getSize(find.byType(AppNavigationButton)).height, before.height);
  });

  testWidgets('Back icon mirrors in right-to-left', (t) async {
    await t.pumpWidget(
      _app(
        AppNavigationButton(role: NavigationButtonRole.back, onPressed: () {}),
        dir: TextDirection.rtl,
      ),
    );
    expect(find.byType(Transform), findsWidgets);
    final flipped = t
        .widgetList<Transform>(find.byType(Transform))
        .any((w) => w.transform.storage[0] == -1);
    expect(flipped, isTrue);
  });

  testWidgets('badge shows a capped count and is read out', (t) async {
    await t.pumpWidget(
      _app(
        AppNavigationButton(
          role: NavigationButtonRole.notifications,
          badge: 120,
          onPressed: () {},
        ),
      ),
    );
    expect(find.text('99+'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('120')), findsWidgets);
  });

  testWidgets(
    'toolbar keeps two visible actions and moves the rest to More; Delete always goes there',
    (t) async {
      final hits = <String>[];
      ToolbarAction a(NavigationButtonRole r) =>
          ToolbarAction(role: r, onPressed: () => hits.add(r.name));
      await t.pumpWidget(
        _app(
          AppToolbar(
            actions: [
              a(NavigationButtonRole.edit),
              a(NavigationButtonRole.share),
              a(NavigationButtonRole.delete),
            ],
          ),
        ),
      );
      expect(find.byType(AppNavigationButton), findsNWidgets(2)); // edit + More
      await t.tap(
        find.bySemanticsLabel(NavigationButtonRole.more.defaultLabel),
      );
      await t.pumpAndSettle();
      expect(
        find.text(NavigationButtonRole.delete.defaultLabel),
        findsOneWidget,
      );
      await t.tap(find.text(NavigationButtonRole.share.defaultLabel));
      await t.pumpAndSettle();
      expect(hits, ['share']);
    },
  );

  testWidgets('modal header asks before discarding edits', (t) async {
    var closed = 0;
    await t.pumpWidget(
      _app(
        AppModalHeader(
          title: 'Tạo lịch',
          dirty: true,
          onClose: () => closed++,
          onConfirm: () {},
        ),
      ),
    );
    await t.tap(find.bySemanticsLabel(NavigationButtonRole.close.defaultLabel));
    await t.pumpAndSettle();
    expect(closed, 0);
    await t.tap(find.text('Tiếp tục sửa'));
    await t.pumpAndSettle();
    expect(closed, 0);
    // The debounce uses the real clock, so wait it out for real.
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 450)),
    );
    await t.tap(find.bySemanticsLabel(NavigationButtonRole.close.defaultLabel));
    await t.pumpAndSettle();
    await t.tap(find.text('Bỏ thay đổi').last);
    await t.pumpAndSettle();
    expect(closed, 1);
  });

  testWidgets('clean modal closes at once', (t) async {
    var closed = 0;
    await t.pumpWidget(
      _app(AppModalHeader(title: 'Tạo lịch', onClose: () => closed++)),
    );
    await t.tap(find.bySemanticsLabel(NavigationButtonRole.close.defaultLabel));
    await t.pumpAndSettle();
    expect(closed, 1);
  });

  testWidgets('inline bar survives a long title at 2x text without overflow', (
    t,
  ) async {
    await t.pumpWidget(
      _app(
        AppInlineTitleBar(
          title: 'Lịch uống thuốc buổi sáng của ông ngoại và bà nội',
          onBack: () {},
          actions: [
            ToolbarAction(role: NavigationButtonRole.edit, onPressed: () {}),
          ],
        ),
        scale: 2,
      ),
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('large title bar renders in a scroll view and collapses', (
    t,
  ) async {
    await t.pumpWidget(
      _app(
        SizedBox(
          height: 600,
          width: 400,
          child: CustomScrollView(
            slivers: [
              const AppLargeTitleBar(title: 'Gia đình'),
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (_, i) => SizedBox(height: 80, child: Text('row $i')),
                  childCount: 30,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Gia đình'), findsWidgets);
    await t.drag(find.text('row 3'), const Offset(0, -400));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}

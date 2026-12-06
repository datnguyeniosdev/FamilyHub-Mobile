import 'package:core/core.dart';
import 'package:design_system/design_system.dart' hide Text;
import 'package:family_hug/app/providers.dart';
import 'package:family_hug/features/checkin/data/in_memory_checkin_repository.dart';
import 'package:family_hug/features/checkin/domain/ports.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

class _Outbox implements ConfirmationOutbox {
  final ids = <String>[];
  @override
  Future<void> add(String id) async => ids.add(id);
  @override
  Future<List<String>> all() async => List.of(ids);
  @override
  Future<void> remove(String id) async => ids.remove(id);
}

void main() {
  for (final mode in AppThemeMode.values) {
    testWidgets('OFFLINE never shows success on F01 (${mode.name})', (t) async {
      final repo = InMemoryCheckInRepository(
        const SystemClock(),
        latency: Duration.zero,
      )..offline = true;
      final box = _Outbox();
      await openApp(
        t,
        session: Session(role: UserRole.member, mode: mode),
        route: '/checkin/oc-demo',
        overrides: [
          checkInRepositoryProvider.overrideWithValue(repo),
          outboxProvider.overrideWithValue(box),
        ],
      );
      await tapText(t, 'Tôi vẫn khỏe');
      expect(find.text('Chờ kết nối'), findsOneWidget);
      expect(find.text('Đã xác nhận'), findsNothing);
      expect(find.textContaining('Chưa gửi tới gia đình'), findsOneWidget);
      expect(box.ids, ['oc-demo']); // kept for retry with the same id
    });

    testWidgets('OFFLINE never shows success on Home (${mode.name})', (
      t,
    ) async {
      final repo = InMemoryCheckInRepository(
        const SystemClock(),
        latency: Duration.zero,
      )..offline = true;
      await openApp(
        t,
        session: Session(role: UserRole.member, mode: mode),
        overrides: [
          checkInRepositoryProvider.overrideWithValue(repo),
          outboxProvider.overrideWithValue(_Outbox()),
        ],
      );
      await tapText(t, 'Tôi vẫn khỏe', first: true);
      expect(find.text('Chờ kết nối'), findsWidgets);
      expect(find.text('Đã xác nhận'), findsNothing);
    });
  }

  testWidgets(
    'screen reader: check-in button has a label, is a live region, is large',
    (t) async {
      final handle = t.ensureSemantics();
      await openApp(
        t,
        session: const Session(
          role: UserRole.member,
          mode: AppThemeMode.senior,
        ),
        route: '/checkin/oc-demo',
      );
      final node = t.getSemantics(
        find.bySemanticsLabel(RegExp('Tôi vẫn khỏe')).first,
      );
      expect(node.label, contains('Tôi vẫn khỏe'));
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.flagsCollection.isLiveRegion, isTrue);
      expect(
        t.getSize(find.byType(CheckInButton)).shortestSide,
        greaterThanOrEqualTo(220),
      );
      handle.dispose();
    },
  );

  testWidgets(
    'touch targets: primary buttons are at least 48 high in every style',
    (t) async {
      for (final mode in AppThemeMode.values) {
        await openApp(
          t,
          session: Session(role: UserRole.admin, mode: mode),
          route: '/settings/privacy',
        );
        for (final b in t.widgetList<AppButton>(find.byType(AppButton))) {
          expect(t.getSize(find.byWidget(b)).height, greaterThanOrEqualTo(48));
        }
      }
    },
  );
}

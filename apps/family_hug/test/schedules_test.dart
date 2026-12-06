import 'package:design_system/design_system.dart';
import 'package:family_hug/features/schedules/domain/schedules.dart';
import 'package:family_hug/features/session/domain/session.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  test('ScheduleRules formats time and days', () {
    expect(ScheduleRules.hm(450), '07:30');
    expect(ScheduleRules.days(ScheduleRules.everyDay), 'Mỗi ngày');
    expect(ScheduleRules.days(ScheduleRules.weekdaysOnly), 'Thứ 2 - Thứ 6');
    expect(ScheduleRules.days({1, 3}), 'T2, T4');
    expect(ScheduleRules.weekdays({}), isNotNull);
    expect(ScheduleRules.question(CheckKind.custom, 'ab'), isNotNull);
    expect(ScheduleRules.question(CheckKind.health, ''), isNull);
  });

  testWidgets(
    'H01 lists the family schedules with time, people and days; members cannot open it',
    (t) async {
      await openApp(t, route: '/schedules');
      expect(
        find.textContaining('07:30 · Con đã đến trường chưa?'),
        findsOneWidget,
      );
      expect(find.textContaining('Bé Bin · Thứ 2 - Thứ 6'), findsOneWidget);
      final h = await openApp(
        t,
        session: const Session(
          role: UserRole.member,
          mode: AppThemeMode.standard,
        ),
        route: '/schedules',
      );
      expect(h.path, '/');
    },
  );

  testWidgets('H01 pause is one tap, in place', (t) async {
    await openApp(t, route: '/schedules');
    final sw = find.byType(AppSwitch).first;
    expect(t.widget<AppSwitch>(sw).value, isTrue);
    await t.tap(sw);
    await settle(t);
    expect(t.widget<AppSwitch>(find.byType(AppSwitch).first).value, isFalse);
    expect(find.textContaining('Tạm dừng đến khi bật lại'), findsOneWidget);
  });

  testWidgets(
    'H02 one editor: Save stays disabled until valid, then saves a real routine',
    (t) async {
      final h = await openApp(t, route: '/schedules');
      await tapText(t, 'Tạo lịch');
      expect(h.path, '/schedules/new');
      expect(find.text('Chọn ít nhất một người'), findsOneWidget);
      AppButton save() =>
          t.widget<AppButton>(find.widgetWithText(AppButton, 'Lưu lịch'));
      expect(save().onPressed, isNull);
      await tapText(t, 'Khoa');
      expect(save().onPressed, isNotNull);
      await tapText(t, 'Tùy chỉnh');
      expect(find.textContaining('ít nhất 3 ký tự'), findsOneWidget);
      expect(save().onPressed, isNull);
      await typeInto(t, 'Câu hỏi', 'Bạn đã ăn tối chưa?');
      await tapText(t, '18:00');
      await tapText(t, 'Thứ 2 - Thứ 6');
      // Preview shows what the person will see and says nothing is sent.
      expect(find.text('Chỉ xem trước, không gửi thật.'), findsOneWidget);
      // Advanced sheet: reminder every 15 min, overdue after 60.
      await tapText(t, 'Nâng cao');
      await tapText(t, 'Mỗi 15 phút');
      await tapText(t, '60 phút');
      await tapButton(t, 'Xong');
      await tapButton(t, 'Lưu lịch');
      expect(h.path, '/schedules');
      expect(
        find.textContaining('18:00 · Bạn đã ăn tối chưa?'),
        findsOneWidget,
      );
      await tapText(t, '18:00 · Bạn đã ăn tối chưa?');
      expect(find.textContaining('Mỗi 15 phút'), findsOneWidget);
      expect(find.textContaining('60 phút'), findsOneWidget);
    },
  );

  testWidgets('H02 cannot save with no day selected', (t) async {
    await openApp(t, route: '/schedules/new');
    await tapText(t, 'Khoa');
    for (final d in ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN']) {
      await tapText(t, d);
    }
    expect(find.text('Chọn ít nhất một ngày'), findsOneWidget);
    expect(
      t.widget<AppButton>(find.widgetWithText(AppButton, 'Lưu lịch')).onPressed,
      isNull,
    );
  });

  testWidgets('H02 leaving with unsaved changes asks first', (t) async {
    final h = await openApp(t, route: '/schedules');
    await tapText(t, 'Tạo lịch');
    await tapText(t, 'Khoa');
    await goBack(t);
    await settle(t);
    expect(find.text('Bỏ thay đổi?'), findsOneWidget);
    await tapDialog(t, 'Tiếp tục sửa');
    expect(h.path, '/schedules/new');
    await goBack(t);
    await settle(t);
    await tapDialog(t, 'Bỏ thay đổi');
    expect(h.path, '/schedules');
  });

  testWidgets('H02 leaving an untouched editor needs no question', (t) async {
    final h = await openApp(t, route: '/schedules');
    await tapText(t, 'Tạo lịch');
    await goBack(t);
    await settle(t);
    expect(find.text('Bỏ thay đổi?'), findsNothing);
    expect(h.path, '/schedules');
  });

  testWidgets(
    'H02 edit prefills the editor and updates the same routine (no duplicate)',
    (t) async {
      final h = await openApp(t, route: '/schedules/s3');
      expect(find.textContaining('Bạn đã uống thuốc chưa?'), findsWidgets);
      await tapButton(t, 'Chỉnh sửa');
      expect(h.path, '/schedules/s3/edit');
      await tapText(t, '06:00');
      await tapButton(t, 'Lưu lịch');
      expect(
        find.textContaining('06:00 · Bạn đã uống thuốc chưa?'),
        findsOneWidget,
      );
      expect(
        find.textContaining('12:00 · Bạn đã uống thuốc chưa?'),
        findsNothing,
      );
      expect(find.textContaining('Bạn đã uống thuốc chưa?'), findsOneWidget);
    },
  );

  testWidgets('H06 delete removes the schedule and Hoàn tác brings it back', (
    t,
  ) async {
    final h = await openApp(t, route: '/schedules');
    await tapText(t, '07:30 · Con đã đến trường chưa?');
    await tapText(t, 'Xóa lịch');
    expect(h.path, '/schedules');
    expect(find.textContaining('Con đã đến trường chưa?'), findsNothing);
    await tapText(t, 'Hoàn tác');
    expect(
      find.textContaining('07:30 · Con đã đến trường chưa?'),
      findsOneWidget,
    );
  });

  test('V3 has all 9 templates (8 fixed + custom, custom last)', () {
    expect(CheckKind.values.length, 9);
    expect(CheckKind.values.last, CheckKind.custom);
    expect(CheckKind.meal.action, 'Đã ăn cơm');
  });

  test('pause: today, a week, skip next, resume (F13)', () {
    final now = DateTime(2026, 12, 4, 9);
    const s = Schedule(
      id: 'x',
      familyId: 'f',
      memberIds: ['a'],
      kind: CheckKind.health,
      minutes: 480,
      weekdays: ScheduleRules.everyDay,
    );
    expect(s.isPaused(now), isFalse);
    final today = s.copyWith(pausedUntil: DateTime(2026, 12, 4));
    expect(today.isPaused(now), isTrue);
    expect(today.pauseLabel(now), 'Tạm dừng hôm nay');
    expect(
      today.isPaused(DateTime(2026, 12, 5, 8)),
      isFalse,
    ); // resumes by itself
    final week = s.copyWith(pausedUntil: DateTime(2026, 12, 10));
    expect(week.pauseLabel(now), 'Tạm dừng đến 10/12');
    expect(s.copyWith(skipNext: true).pauseLabel(now), 'Bỏ qua lần tới');
    expect(s.copyWith(skipNext: true).isPaused(now), isFalse);
    expect(week.resumed().pauseLabel(now), isNull);
  });

  testWidgets('H06 pause a week, then resume, in place', (t) async {
    await openApp(t, route: '/schedules/s1');
    await tapText(t, '7 ngày');
    expect(find.textContaining('Tạm dừng đến'), findsWidgets);
    await tapText(t, 'Tiếp tục lịch');
    expect(find.textContaining('Tạm dừng đến'), findsNothing);
    expect(find.text('7 ngày'), findsOneWidget);
  });

  test('pause ranges: weekend, summer break, booked ahead (F13)', () {
    // Friday 4 Dec 2026 -> weekend is Sat 5 - Sun 6.
    final (a, b) = ScheduleRules.weekend(DateTime(2026, 12, 4, 9));
    expect((a.day, b.day), (5, 6));
    expect(
      ScheduleRules.weekend(DateTime(2026, 12, 6)).$1.day,
      6,
    ); // Sunday: today only
    final (s1, e1) = ScheduleRules.summerBreak(DateTime(2026, 12, 4));
    expect((s1, e1), (DateTime(2027, 6, 1), DateTime(2027, 8, 31)));
    final now = DateTime(2026, 12, 4, 9);
    const base = Schedule(
      id: 'x',
      familyId: 'f',
      memberIds: ['a'],
      kind: CheckKind.health,
      minutes: 480,
      weekdays: ScheduleRules.everyDay,
    );
    final booked = base.copyWith(pausedFrom: a, pausedUntil: b);
    expect(
      booked.isPaused(now),
      isFalse,
    ); // starts tomorrow: still running today
    expect(booked.pauseLabel(now), 'Tạm dừng từ 05/12 đến 06/12');
    expect(booked.isPaused(DateTime(2026, 12, 5, 8)), isTrue);
    expect(
      booked.isPaused(DateTime(2026, 12, 7, 8)),
      isFalse,
    ); // over by itself
  });

  testWidgets('H01 filter shows only running or only paused routines', (
    t,
  ) async {
    await openApp(t, route: '/schedules');
    expect(
      find.textContaining('07:30 · Con đã đến trường chưa?'),
      findsOneWidget,
    );
    await tapText(
      t,
      'Tạm dừng',
      first: true,
    ); // segment: none paused in the demo data
    expect(find.text('Không có lịch nào'), findsOneWidget);
    expect(
      find.textContaining('07:30 · Con đã đến trường chưa?'),
      findsNothing,
    );
    await tapText(t, 'Đang chạy');
    expect(
      find.textContaining('07:30 · Con đã đến trường chưa?'),
      findsOneWidget,
    );
  });

  testWidgets('G01 has a family switch in the header', (t) async {
    final h = await openApp(t, route: '/admin/members');
    await t.tap(find.byTooltip('Chuyển gia đình'));
    await settle(t);
    expect(h.path, '/admin/switch');
  });
}

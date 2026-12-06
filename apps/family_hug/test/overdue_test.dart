import 'package:family_hug/features/family/domain/family.dart';
import 'package:flutter_test/flutter_test.dart';

FamilyMember _m(String id, MemberStatus s, [int late = 0]) => FamilyMember(
  id: id,
  name: id,
  question: 'q',
  timeLabel: '08:00',
  status: s,
  phone: '0',
  overdueMinutes: late,
);

void main() {
  test('levels: light < 30, medium 30-60, heavy > 60', () {
    expect(OverdueLevel.of(1), OverdueLevel.light);
    expect(OverdueLevel.of(29), OverdueLevel.light);
    expect(OverdueLevel.of(30), OverdueLevel.medium);
    expect(OverdueLevel.of(60), OverdueLevel.medium);
    expect(OverdueLevel.of(61), OverdueLevel.heavy);
  });

  test('labels are short: 45 phút, 1 giờ, 2 giờ 10', () {
    expect(overdueLabel(45), '45 phút');
    expect(overdueLabel(60), '1 giờ');
    expect(overdueLabel(130), '2 giờ 10');
    expect(overdueLabel(125), '2 giờ 05');
  });

  test('overdue people are sorted most overdue first; only overdue ones', () {
    final o = FamilyOverview(
      id: 'f',
      name: 'F',
      sosToday: 0,
      members: [
        _m('a', MemberStatus.overdue, 40),
        _m('b', MemberStatus.confirmed),
        _m('c', MemberStatus.overdue, 200),
        _m('d', MemberStatus.pending),
        _m('e', MemberStatus.overdue, 95),
      ],
    );
    expect(o.overdueSorted.map((m) => m.id), ['c', 'e', 'a']);
    expect(o.worst!.id, 'c');
    expect(o.total, 5);
    expect(o.confirmed + o.pending + o.overdue, o.total);
  });

  test('nobody overdue: no worst', () {
    final o = FamilyOverview(
      id: 'f',
      name: 'F',
      sosToday: 0,
      members: [_m('a', MemberStatus.confirmed)],
    );
    expect(o.worst, isNull);
    expect(o.overdueSorted, isEmpty);
  });
}

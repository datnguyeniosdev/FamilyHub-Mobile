import 'package:core/core.dart';

import '../domain/schedules.dart';

class InMemorySchedulesRepository implements SchedulesRepository {
  InMemorySchedulesRepository({
    this.latency = const Duration(milliseconds: 200),
  });
  final Duration latency;
  var _n = 0;

  final _items = <String, Schedule>{
    's1': const Schedule(
      id: 's1',
      familyId: 'nguyen',
      memberIds: ['ba'],
      kind: CheckKind.health,
      minutes: 480,
      weekdays: ScheduleRules.everyDay,
    ),
    's2': const Schedule(
      id: 's2',
      familyId: 'nguyen',
      memberIds: ['kid'],
      kind: CheckKind.school,
      minutes: 450,
      weekdays: ScheduleRules.weekdaysOnly,
    ),
    's3': const Schedule(
      id: 's3',
      familyId: 'nguyen',
      memberIds: ['me'],
      kind: CheckKind.medicine,
      minutes: 720,
      weekdays: ScheduleRules.everyDay,
    ),
    's4': const Schedule(
      id: 's4',
      familyId: 'nguyen',
      memberIds: ['teen'],
      kind: CheckKind.home,
      minutes: 1050,
      weekdays: ScheduleRules.weekdaysOnly,
    ),
    's5': const Schedule(
      id: 's5',
      familyId: 'nguyen',
      memberIds: ['ong'],
      kind: CheckKind.health,
      minutes: 490,
      weekdays: ScheduleRules.everyDay,
    ),
  };

  @override
  Future<Result<List<Schedule>>> all(String familyId) async {
    await Future<void>.delayed(latency);
    final list = _items.values.where((s) => s.familyId == familyId).toList()
      ..sort((a, b) => a.minutes.compareTo(b.minutes));
    return Ok(list);
  }

  @override
  Future<Result<Schedule>> save(Schedule s) async {
    final saved = s.id.isEmpty
        ? Schedule(
            id: 'n${++_n}',
            familyId: s.familyId,
            memberIds: s.memberIds,
            kind: s.kind,
            minutes: s.minutes,
            weekdays: s.weekdays,
            customQuestion: s.customQuestion,
            rules: s.rules,
            active: s.active,
          )
        : s;
    _items[saved.id] = saved;
    return Ok(saved);
  }

  @override
  Future<Result<void>> delete(String id) async {
    _items.remove(id);
    return const Ok(null);
  }
}

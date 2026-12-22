import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gunum/dates.dart';
import 'package:gunum/reminders.dart';
import 'package:gunum/store.dart';
import 'package:gunum/templates.dart';

void main() {
  late Store s;
  var now = DateTime(2026, 12, 22, 10, 0);
  setUp(() {
    now = DateTime(2026, 12, 22, 10, 0);
    s = Store()..clock = () => now;
  });

  test('hesablar: ad yoxlanışı, limit, ayrı data', () async {
    await expectLater(s.createAccount('  '), throwsA(isA<StoreError>()));
    await s.createAccount(' İlahə ');
    expect(s.active!.name, 'İlahə');
    await expectLater(s.createAccount('ilahə'), throwsA(isA<StoreError>()));
    await s.addTask(title: 'A işi', date: s.today);
    final a = s.activeId!;
    await s.createAccount('Bob');
    expect(s.tasks, isEmpty);
    await s.addTask(title: 'B işi', date: s.today);
    await s.switchAccount(a);
    expect(s.tasks.values.single.title, 'A işi');
    for (final n in ['C', 'D', 'E']) {
      await s.createAccount(n);
    }
    await expectLater(s.createAccount('F'), throwsA(isA<StoreError>()));
    await s.deleteAccount(s.activeId!);
    expect(s.accounts.length, 4);
    expect(s.activeId, a);
    expect(s.tasks.values.single.title, 'A işi');
  });

  test('faiz, seriya, daşınma', () async {
    await s.createAccount('A');
    await s.addHabit(title: 'Su');
    final h = s.habits.values.single;
    await s.toggleHabit(h, s.today);
    await s.addTask(title: 'İş', date: s.today);
    expect(s.dayStats(s.today).pct, 50);
    now = DateTime(2026, 12, 23, 9);
    expect(s.streaks(h), (current: 1, best: 1));
    await s.toggleHabit(h, s.today);
    expect(s.streaks(h).current, 2);
    expect(s.autoCarry().single.title, 'İş');
    expect(s.tasks.values.single.dueDate, '2026-12-23');
    s.dayStartHour = 3;
    now = DateTime(2027, 1, 1, 1, 30);
    expect(s.today, '2026-12-31');
  });

  test('hədəf bir dəfə tamamlanır', () async {
    await s.createAccount('A');
    await s.addGoal(title: 'Kitab', target: 2, unit: 'kitab');
    final g = s.goals.values.single;
    expect(s.setGoalProgress(g, 1), isFalse);
    expect(s.setGoalProgress(g, 2), isTrue);
    expect(s.setGoalProgress(g, 3), isFalse);
    expect(g.current, 2);
    s.setGoalProgress(g, 1);
    expect(g.done, isFalse);
  });

  test('xatırlatmalar', () async {
    await s.createAccount('A');
    await s.addTask(title: 'Keçmiş', date: s.today, time: '09:00', remind: true);
    await s.addTask(title: 'Gələcək', date: s.today, time: '12:30', remind: true);
    await s.addTask(title: 'Səssiz', date: s.today, time: '13:00');
    await s.addHabit(title: 'Su', remindTime: '11:00');
    var r = upcoming(s);
    expect(r[0].title, 'Su');
    expect(r[0].at, DateTime(2026, 12, 22, 11));
    expect(r[1].title, 'Gələcək');
    expect(r.where((x) => x.title == 'Su').length, 21);
    expect(r.map((x) => x.id).toSet().length, r.length);
    await s.toggleHabit(s.habits.values.single, s.today);
    await s.toggleTask(s.tasks.values.firstWhere((t) => t.title == 'Gələcək'));
    r = upcoming(s);
    expect(r.first.at, DateTime(2026, 12, 23, 11));
    await s.setMorning('08:00');
    expect(upcoming(s).firstWhere((x) => x.tag == 'morning').body, 'Bu gün 3 iş səni gözləyir.');
  });

  test('1.x ixracı idxal olunur, zədəli fayl rədd edilir', () async {
    await s.createAccount('A');
    await expectLater(s.importJson('{"a":1}'), throwsA(isA<StoreError>()));
    await expectLater(s.importJson('salam'), throwsA(isA<StoreError>()));
    final n = await s.importJson(jsonEncode({
      'app': 'Günüm',
      'settings': {'day_start_hour': 2, 'morning_time': '09:00'},
      'tasks': [
        {'id': 't', 'title': 'Köhnə', 'due_date': '2026-12-22', 'due_time': null, 'priority': 'high', 'remind': false, 'done_at': null, 'carry_count': 1, 'created_at': '2026-12-01T00:00:00Z'}
      ],
      'habits': [
        {'id': 'h', 'title': 'Su', 'weekdays': [1, 2], 'remind_time': null, 'start_date': '2026-12-01', 'archived_at': null, 'created_at': '2026-12-01T00:00:00Z'}
      ],
      'habit_logs': [
        {'id': 'h_2026-12-22', 'habit_id': 'h', 'day': '2026-12-22', 'done': true}
      ],
    }));
    expect(n, 2);
    expect(s.habitDone(s.habits['h']!, '2026-12-22'), isTrue);
    expect(s.dayStartHour, 2);
    final again = Store()..clock = () => now;
    await again.createAccount('B');
    await again.importJson(s.exportJson());
    expect(again.exportJson(), s.exportJson());
  });

  test('Azərbaycan hərfləri və şablonlar', () {
    expect(azLower('İyun IŞIQ'), 'iyun ışıq');
    expect(longLabel('2026-12-22'), '22 dekabr, çərşənbə axşamı');
    for (final p in templatePacks) {
      expect(p.items, isNotEmpty);
    }
  });
}

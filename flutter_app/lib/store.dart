import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'dates.dart';
import 'models.dart';

class StoreError implements Exception {
  StoreError(this.message);
  final String message;
  @override
  String toString() => message;
}

final store = Store();

/// Tətbiqin bütün datası və məntiqi. Hər hesabın öz faylı var: data_<id>.json.
class Store extends ChangeNotifier {
  static const maxAccounts = 5;
  static const nameMax = 30;

  /// null olduqda (testlərdə) heç nə diskə yazılmır.
  Directory? dir;
  final Map<String, String> _memory = {};
  DateTime Function() clock = DateTime.now;

  List<Account> accounts = [];
  String? activeId;

  final Map<String, Task> tasks = {};
  final Map<String, Habit> habits = {};
  final Set<String> logs = {}; // "<habitId>_<gün>"
  final Map<String, Goal> goals = {};
  int dayStartHour = 0;
  String? morningTime;
  String? celebratedDay; // günün təbriki bir dəfə göstərilir

  Account? get active {
    for (final a in accounts) {
      if (a.id == activeId) return a;
    }
    return null;
  }

  // ---------- disk ----------
  Future<void> _queue = Future.value();

  Future<String?> _read(String name) async {
    if (dir == null) return _memory[name];
    final f = File('${dir!.path}/$name');
    return await f.exists() ? f.readAsString() : null;
  }

  /// Yazılar növbə ilə gedir; əvvəl müvəqqəti fayla yazılır ki, yarımçıq fayl qalmasın.
  Future<void> _write(String name, String text) {
    if (dir == null) {
      _memory[name] = text;
      return Future.value();
    }
    final path = '${dir!.path}/$name';
    return _queue = _queue.then((_) async {
      await File('$path.tmp').writeAsString(text, flush: true);
      await File('$path.tmp').rename(path);
    }).catchError((Object e) {
      debugPrint('Yazılmadı: $e');
    });
  }

  Future<void> _delete(String name) {
    _memory.remove(name);
    if (dir == null) return Future.value();
    final f = File('${dir!.path}/$name');
    return _queue = _queue.then((_) async {
      if (await f.exists()) await f.delete();
    });
  }

  Future<void> flush() => _queue;

  Future<Json?> _readJson(String name) async {
    final text = await _read(name);
    if (text == null) return null;
    try {
      return jsonDecode(text) as Json;
    } catch (_) {
      await _write('$name.bad', text); // zədəli fayl itirilmir
      return null;
    }
  }

  Future<void> load() async {
    final j = await _readJson('accounts.json');
    accounts = [for (final a in (j?['accounts'] as List? ?? [])) Account.fromJson(a as Json)];
    activeId = j?['active'] as String?;
    if (active == null && accounts.isNotEmpty) activeId = accounts.first.id;
    await _loadData();
  }

  Future<void> _loadData() async {
    _clear();
    final a = active;
    if (a != null) {
      final j = await _readJson('data_${a.id}.json');
      if (j != null) _merge(j);
    }
    notifyListeners();
  }

  void _clear() {
    tasks.clear();
    habits.clear();
    logs.clear();
    goals.clear();
    dayStartHour = 0;
    morningTime = null;
    celebratedDay = null;
  }

  void _merge(Json j) {
    // Əvvəlcə hamısı oxunur: fayl səhvdirsə, mövcud dataya toxunulmur
    final t = [for (final x in (j['tasks'] as List? ?? [])) Task.fromJson(x as Json)];
    final h = [for (final x in (j['habits'] as List? ?? [])) Habit.fromJson(x as Json)];
    final g = [for (final x in (j['goals'] as List? ?? [])) Goal.fromJson(x as Json)];
    final l = [
      for (final x in (j['habit_logs'] as List? ?? []))
        if ((x as Json)['done'] == true) '${x['habit_id']}_${x['day']}'
    ];
    for (final x in t) {
      tasks[x.id] = x;
    }
    for (final x in h) {
      habits[x.id] = x;
    }
    for (final x in g) {
      goals[x.id] = x;
    }
    logs.addAll(l);
    final s = j['settings'];
    if (s is Map) {
      dayStartHour = (s['day_start_hour'] as num?)?.toInt() ?? 0;
      morningTime = s['morning_time'] as String?;
      celebratedDay = s['celebrated_day'] as String?;
    }
  }

  Json _toJson() => {
        'app': 'Günüm',
        'version': 2,
        'settings': {'day_start_hour': dayStartHour, 'morning_time': morningTime, 'celebrated_day': celebratedDay},
        'tasks': [for (final t in tasks.values) t.toJson()],
        'habits': [for (final h in habits.values) h.toJson()],
        'habit_logs': [
          for (final l in logs) {'id': l, 'habit_id': l.substring(0, l.length - 11), 'day': l.substring(l.length - 10), 'done': true}
        ],
        'goals': [for (final g in goals.values) g.toJson()],
      };

  Future<void> _changed() {
    notifyListeners();
    final a = active;
    if (a == null) return Future.value();
    return _write('data_${a.id}.json', jsonEncode(_toJson()));
  }

  // ---------- hesablar ----------
  Future<void> _saveAccounts() =>
      _write('accounts.json', jsonEncode({'active': activeId, 'accounts': [for (final a in accounts) a.toJson()]}));

  String _checkName(String raw, {String? exceptId}) {
    final name = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (name.isEmpty) throw StoreError('Adınızı yazın.');
    if (name.length > nameMax) throw StoreError('Ad ən çox $nameMax simvol ola bilər.');
    if (accounts.any((a) => a.id != exceptId && azLower(a.name) == azLower(name))) throw StoreError('Bu adda hesab artıq var.');
    return name;
  }

  Future<void> createAccount(String raw) async {
    if (accounts.length >= maxAccounts) throw StoreError('Ən çox $maxAccounts hesab aça bilərsiniz.');
    final name = _checkName(raw);
    final used = accounts.map((a) => a.color).toSet();
    final color = [0, 1, 2, 3, 4].firstWhere((c) => !used.contains(c), orElse: () => 0);
    final a = Account(id: uid(), name: name, color: color);
    accounts.add(a);
    activeId = a.id;
    await _saveAccounts();
    await _loadData();
  }

  Future<void> renameAccount(String id, String raw) async {
    final name = _checkName(raw, exceptId: id);
    accounts.firstWhere((a) => a.id == id).name = name;
    notifyListeners();
    await _saveAccounts();
  }

  Future<void> switchAccount(String id) async {
    if (id == activeId || !accounts.any((a) => a.id == id)) return;
    activeId = id;
    await _saveAccounts();
    await _queue;
    await _loadData();
  }

  Future<void> deleteAccount(String id) async {
    accounts.removeWhere((a) => a.id == id);
    final wasActive = id == activeId;
    if (wasActive) activeId = accounts.isEmpty ? null : accounts.first.id;
    await _saveAccounts();
    await _delete('data_$id.json');
    if (wasActive) {
      await _loadData();
    } else {
      notifyListeners();
    }
  }

  Future<void> wipe() {
    _clear();
    return _changed();
  }

  // ---------- ümumi ----------
  static final _rnd = Random.secure();
  static String uid() => List.generate(16, (_) => _rnd.nextInt(256).toRadixString(16).padLeft(2, '0')).join();

  String _now() => clock().toUtc().toIso8601String();

  /// Məntiqi "bu gün": günün bitmə saatı 03:00-dırsa, gecə 01:30-da hələ dünən sayılır.
  String get today {
    final n = clock();
    return keyOf(DateTime(n.year, n.month, n.day, n.hour - dayStartHour, n.minute));
  }

  Future<void> setDayStart(int h) {
    dayStartHour = h;
    return _changed();
  }

  Future<void> setMorning(String? t) {
    morningTime = t;
    return _changed();
  }

  /// true qaytarırsa, bu gün üçün təbrik ilk dəfə göstərilir.
  bool claimCelebration() {
    if (!dayStats(today).full || celebratedDay == today) return false;
    celebratedDay = today;
    _changed();
    return true;
  }

  // ---------- tapşırıqlar ----------
  Future<void> addTask({required String title, String? date, String? time, bool high = false, bool remind = false}) {
    final t = Task(id: uid(), title: title.trim(), dueDate: date, dueTime: time, high: high, remind: remind && time != null && date != null, createdAt: _now());
    tasks[t.id] = t;
    return _changed();
  }

  Future<void> updateTask(Task t, void Function(Task) change) {
    change(t);
    if (t.dueTime == null || t.dueDate == null) t.remind = false;
    return _changed();
  }

  Future<void> toggleTask(Task t) => updateTask(t, (x) => x.doneAt = x.done ? null : _now());

  Future<void> deleteTask(Task t) {
    tasks.remove(t.id);
    return _changed();
  }

  static int _cmpTime(String? a, String? b) {
    if (a != null && b != null) return a.compareTo(b);
    if (a != null) return -1;
    return b != null ? 1 : 0;
  }

  static int _taskSort(Task a, Task b) {
    if (a.done != b.done) return a.done ? 1 : -1;
    if (a.high != b.high) return a.high ? -1 : 1;
    final t = _cmpTime(a.dueTime, b.dueTime);
    return t != 0 ? t : a.createdAt.compareTo(b.createdAt);
  }

  List<Task> tasksOn(String key) => tasks.values.where((t) => t.dueDate == key).toList()..sort(_taskSort);
  List<Task> get inbox => tasks.values.where((t) => t.dueDate == null && !t.done).toList()..sort(_taskSort);

  /// Keçmişdən qalan tamamlanmamış tapşırıqları bu günə keçirir və onları qaytarır.
  List<Task> autoCarry() {
    final late = tasks.values.where((t) => !t.done && t.dueDate != null && t.dueDate!.compareTo(today) < 0).toList();
    for (final t in late) {
      t.dueDate = today;
      t.carryCount++;
    }
    if (late.isNotEmpty) _changed();
    return late;
  }

  // ---------- vərdişlər ----------
  Future<void> addHabit({required String title, List<int> weekdays = const [1, 2, 3, 4, 5, 6, 7], String? remindTime}) {
    final h = Habit(id: uid(), title: title.trim(), weekdays: [...weekdays]..sort(), remindTime: remindTime, startDate: today, createdAt: _now());
    habits[h.id] = h;
    return _changed();
  }

  Future<void> updateHabit(Habit h, void Function(Habit) change) {
    change(h);
    h.weekdays.sort();
    return _changed();
  }

  /// Bu gündən görünmür, keçmiş günlərin statistikası qalır.
  Future<void> archiveHabit(Habit h) => updateHabit(h, (x) => x.archivedAt = today);

  bool scheduledOn(Habit h, String key) =>
      h.startDate.compareTo(key) <= 0 && (h.archivedAt == null || key.compareTo(h.archivedAt!) < 0) && h.weekdays.contains(isoWeekday(key));

  List<Habit> habitsOn(String key) => habits.values.where((h) => scheduledOn(h, key)).toList()
    ..sort((a, b) {
      final t = _cmpTime(a.remindTime, b.remindTime);
      return t != 0 ? t : a.createdAt.compareTo(b.createdAt);
    });

  List<Habit> get activeHabits => habits.values.where((h) => h.archivedAt == null).toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  bool habitDone(Habit h, String key) => logs.contains('${h.id}_$key');

  Future<void> toggleHabit(Habit h, String key) {
    final id = '${h.id}_$key';
    if (!logs.remove(id)) logs.add(id);
    return _changed();
  }

  /// Yalnız planlaşdırılan günlər sayılır; bu gün hələ bitmədiyi üçün seriyanı qırmır.
  ({int current, int best}) streaks(Habit h) {
    var run = 0, best = 0;
    for (var k = h.startDate; k.compareTo(today) <= 0; k = addDays(k, 1)) {
      if (!scheduledOn(h, k)) continue;
      if (habitDone(h, k)) {
        run++;
        best = max(best, run);
      } else if (k != today) {
        run = 0;
      }
    }
    return (current: run, best: best);
  }

  // ---------- hədəflər ----------
  List<Goal> get goalList => goals.values.toList()
    ..sort((a, b) => a.done != b.done ? (a.done ? 1 : -1) : b.createdAt.compareTo(a.createdAt));

  Future<void> addGoal({required String title, required int target, String unit = ''}) {
    final g = Goal(id: uid(), title: title.trim(), target: target, unit: unit.trim(), createdAt: _now());
    goals[g.id] = g;
    return _changed();
  }

  /// true qaytarırsa, hədəf məhz indi tamamlandı.
  bool setGoalProgress(Goal g, int value) {
    final was = g.done;
    g.current = value.clamp(0, g.target);
    g.doneAt = g.current >= g.target ? (g.doneAt ?? _now()) : null;
    _changed();
    return !was && g.done;
  }

  Future<void> updateGoal(Goal g, {required String title, required int target, required String unit}) {
    g
      ..title = title.trim()
      ..target = target
      ..unit = unit.trim()
      ..current = min(g.current, target);
    g.doneAt = g.current >= target ? (g.doneAt ?? _now()) : null;
    return _changed();
  }

  Future<void> deleteGoal(Goal g) {
    goals.remove(g.id);
    return _changed();
  }

  // ---------- göstəricilər ----------
  DayStats dayStats(String key) {
    final ts = tasksOn(key), hs = habitsOn(key);
    return DayStats(ts.where((t) => t.done).length + hs.where((h) => habitDone(h, key)).length, ts.length + hs.length);
  }

  bool get isEmpty => tasks.isEmpty && activeHabits.isEmpty;

  /// Ən məhsuldar həftə günü (1–7). 7 günlük data yoxdursa null.
  int? get bestWeekday {
    String? first;
    for (final d in [...tasks.values.map((t) => t.dueDate).nonNulls, ...habits.values.map((h) => h.startDate)]) {
      if (first == null || d.compareTo(first) < 0) first = d;
    }
    if (first == null || diffDays(first, today) < 6) return null;
    final from = diffDays(first, today) > 365 ? addDays(today, -365) : first;
    final sum = List.filled(8, 0), cnt = List.filled(8, 0);
    for (var k = from; k.compareTo(today) <= 0; k = addDays(k, 1)) {
      sum[isoWeekday(k)] += dayStats(k).done;
      cnt[isoWeekday(k)]++;
    }
    int? best;
    var top = 0.0;
    for (var w = 1; w <= 7; w++) {
      final avg = cnt[w] == 0 ? 0.0 : sum[w] / cnt[w];
      if (avg > top) {
        top = avg;
        best = w;
      }
    }
    return best;
  }

  // ---------- ehtiyat nüsxə ----------
  String exportJson() => const JsonEncoder.withIndent('  ').convert(_toJson());

  Future<int> importJson(String text) async {
    final Json j;
    try {
      j = jsonDecode(text) as Json;
      if (j['tasks'] is! List && j['habits'] is! List) throw const FormatException();
      _merge(j);
    } catch (_) {
      throw StoreError('Bu fayl Günüm ehtiyat nüsxəsi deyil.');
    }
    await _changed();
    return (j['tasks'] as List? ?? []).length + (j['habits'] as List? ?? []).length + (j['goals'] as List? ?? []).length;
  }
}

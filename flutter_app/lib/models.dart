// Data modelləri. JSON açarları əvvəlki (1.x) versiyanın ixrac faylı ilə eynidir, ona görə köhnə ixracı idxal etmək olur.

typedef Json = Map<String, dynamic>;

class Account {
  Account({required this.id, required this.name, required this.color});
  final String id;
  String name;
  final int color;

  Json toJson() => {'id': id, 'name': name, 'color': color};
  factory Account.fromJson(Json j) => Account(id: j['id'] as String, name: j['name'] as String, color: j['color'] as int? ?? 0);
}

class Task {
  Task({
    required this.id,
    required this.title,
    this.dueDate,
    this.dueTime,
    this.high = false,
    this.remind = false,
    this.doneAt,
    this.carryCount = 0,
    required this.createdAt,
  });
  final String id;
  String title;
  String? dueDate;
  String? dueTime;
  bool high;
  bool remind;
  String? doneAt;
  int carryCount;
  final String createdAt;

  bool get done => doneAt != null;

  Json toJson() => {
        'id': id,
        'title': title,
        'due_date': dueDate,
        'due_time': dueTime,
        'priority': high ? 'high' : 'normal',
        'remind': remind,
        'done_at': doneAt,
        'carry_count': carryCount,
        'created_at': createdAt,
      };

  factory Task.fromJson(Json j) => Task(
        id: j['id'] as String,
        title: j['title'] as String,
        dueDate: j['due_date'] as String?,
        dueTime: j['due_time'] as String?,
        high: j['priority'] == 'high',
        remind: j['remind'] == true,
        doneAt: j['done_at'] as String?,
        carryCount: (j['carry_count'] as num?)?.toInt() ?? 0,
        createdAt: j['created_at'] as String? ?? '',
      );
}

class Habit {
  Habit({
    required this.id,
    required this.title,
    required this.weekdays,
    this.remindTime,
    required this.startDate,
    this.archivedAt,
    required this.createdAt,
  });
  final String id;
  String title;
  List<int> weekdays;
  String? remindTime;
  final String startDate;
  String? archivedAt;
  final String createdAt;

  Json toJson() => {
        'id': id,
        'title': title,
        'weekdays': weekdays,
        'remind_time': remindTime,
        'start_date': startDate,
        'archived_at': archivedAt,
        'created_at': createdAt,
      };

  factory Habit.fromJson(Json j) => Habit(
        id: j['id'] as String,
        title: j['title'] as String,
        weekdays: (j['weekdays'] as List?)?.map((e) => (e as num).toInt()).toList() ?? [1, 2, 3, 4, 5, 6, 7],
        remindTime: j['remind_time'] as String?,
        startDate: j['start_date'] as String,
        archivedAt: j['archived_at'] as String?,
        createdAt: j['created_at'] as String? ?? '',
      );
}

class Goal {
  Goal({required this.id, required this.title, required this.target, this.current = 0, this.unit = '', this.doneAt, required this.createdAt});
  final String id;
  String title;
  int target;
  int current;
  String unit;
  String? doneAt;
  final String createdAt;

  bool get done => doneAt != null;
  double get ratio => target <= 0 ? 0 : (current / target).clamp(0, 1).toDouble();

  Json toJson() => {'id': id, 'title': title, 'target': target, 'current': current, 'unit': unit, 'done_at': doneAt, 'created_at': createdAt};

  factory Goal.fromJson(Json j) => Goal(
        id: j['id'] as String,
        title: j['title'] as String,
        target: (j['target'] as num).toInt(),
        current: (j['current'] as num?)?.toInt() ?? 0,
        unit: j['unit'] as String? ?? '',
        doneAt: j['done_at'] as String?,
        createdAt: j['created_at'] as String? ?? '',
      );
}

class DayStats {
  const DayStats(this.done, this.total);
  final int done;
  final int total;
  int get pct => total == 0 ? 0 : (done * 100 / total).round();
  double get ratio => total == 0 ? 0 : done / total;
  bool get full => total > 0 && done == total;
}

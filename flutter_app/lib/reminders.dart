import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'dates.dart';
import 'platform.dart';
import 'store.dart';

class Reminder {
  const Reminder(this.tag, this.at, this.title, this.body);
  final String tag;
  final DateTime at;
  final String title;
  final String body;

  /// Məzmundan alınan sabit nömrə: heç nə dəyişməyibsə, alarm yenidən qurulmur.
  int get id {
    var h = 0x811c9dc5; // FNV-1a
    for (final c in '$tag|${at.millisecondsSinceEpoch}|$title|$body'.codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0x7fffffff;
    }
    return h < 1000 ? h + 1000 : h; // 1000-dən kiçik nömrələr yoxlama bildirişləri üçündür
  }
}

const _days = 21;
const _max = 150; // bəzi telefonlar tətbiqə ən çox 500 alarm verir

DateTime _at(String day, String time) {
  final d = parseKey(day);
  final p = time.split(':').map(int.parse).toList();
  return DateTime(d.year, d.month, d.day, p[0], p[1]);
}

/// Aktiv hesabın qarşıdakı xatırlatmaları.
List<Reminder> upcoming(Store s) {
  final now = s.clock();
  final out = <Reminder>[];
  final open = s.tasks.values.where((t) => !t.done && t.dueDate != null).toList();
  for (final t in open) {
    if (t.remind && t.dueTime != null) {
      out.add(Reminder('task-${t.id}', _at(t.dueDate!, t.dueTime!), t.title, t.high ? 'Vacib tapşırığın vaxtı çatdı' : 'Tapşırığın vaxtı çatdı'));
    }
  }
  final start = keyOf(now);
  for (var i = 0; i < _days; i++) {
    final k = addDays(start, i);
    final hs = s.habitsOn(k).where((h) => !s.habitDone(h, k)).toList();
    for (final h in hs) {
      if (h.remindTime != null) out.add(Reminder('habit-${h.id}', _at(k, h.remindTime!), h.title, 'Vərdişin vaxtı çatdı'));
    }
    if (s.morningTime != null) {
      final n = hs.length + open.where((t) => t.dueDate!.compareTo(k) <= 0).length;
      out.add(Reminder('morning', _at(k, s.morningTime!), 'Sabahın xeyir!', n > 0 ? 'Bu gün $n iş səni gözləyir.' : 'Bu gün üçün hələ plan yoxdur. Günü birlikdə planlayaq?'));
    }
  }
  out.removeWhere((r) => !r.at.isAfter(now));
  out.sort((a, b) => a.at.compareTo(b.at));
  return out.length > _max ? out.sublist(0, _max) : out;
}

final reminders = Reminders();

class Reminders {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  Timer? _timer;
  Future<void> _job = Future.value();

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'gunum_reminders',
      'Xatırlatmalar',
      channelDescription: 'Tapşırıq, vərdiş və səhər planı xatırlatmaları',
      importance: Importance.max,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      color: Color(0xFF2F5BEA),
    ),
  );

  Future<void> init() async {
    tzdata.initializeTimeZones();
    await _plugin.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('ic_notify')));
    _ready = true;
    store.addListener(schedule);
    await sync();
  }

  /// Ardıcıl dəyişikliklərdən sonra bir dəfə işləyir.
  void schedule() {
    if (!_ready) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 500), sync);
  }

  /// Telefondakı alarmları datanın son vəziyyətinə uyğunlaşdırır.
  Future<void> sync() {
    _timer?.cancel();
    if (!_ready) return Future.value();
    return _job = _job.then((_) => _sync()).catchError((Object e) => debugPrint('Xatırlatmalar qurulmadı: $e'));
  }

  Future<void> _sync() async {
    final want = {for (final r in upcoming(store)) r.id: r};
    final have = {for (final p in await _plugin.pendingNotificationRequests()) p.id};
    for (final id in have) {
      if (id >= 1000 && !want.containsKey(id)) await _plugin.cancel(id: id);
    }
    for (final e in want.entries) {
      if (!have.contains(e.key)) await _set(e.key, e.value.title, e.value.body, e.value.at);
    }
  }

  Future<void> _set(int id, String title, String body, DateTime at) async {
    Future<void> go(AndroidScheduleMode mode) => _plugin.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: tz.TZDateTime.from(at.toUtc(), tz.UTC), // mütləq an: saat qurşağından asılı deyil
          notificationDetails: _details,
          androidScheduleMode: mode,
        );
    try {
      // Zəngli saatla eyni mexanizm: Android bunu batareya qənaətində də gecikdirmir
      await go(AndroidScheduleMode.alarmClock);
    } on PlatformException {
      await go(AndroidScheduleMode.inexactAllowWhileIdle);
    }
  }

  /// İcazə istəyir. Verilibsə, dərhal təsdiq bildirişi göndərir ki, işlədiyi görünsün.
  Future<bool> enable() async {
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await android?.requestNotificationsPermission();
    final ok = await Platform.notificationsAllowed();
    if (ok) {
      await sendNow('Bildirişlər aktivdir', 'Xatırlatmalar bu şəkildə gələcək.');
      await sync();
    }
    return ok;
  }

  Future<void> sendNow(String title, String body) => _plugin.show(id: 1, title: title, body: body, notificationDetails: _details);

  Future<void> sendInOneMinute() =>
      _set(2, 'Yoxlama bildirişi', 'Günüm bağlı olanda da xatırlatmalar gəlir.', DateTime.now().add(const Duration(minutes: 1)));

  Future<void> openSettings() async => _plugin.openAppNotificationSettings();
}

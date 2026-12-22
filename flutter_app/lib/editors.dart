import 'package:flutter/material.dart';

import 'dates.dart';
import 'models.dart';
import 'platform.dart';
import 'reminders.dart';
import 'screens/templates_screen.dart';
import 'store.dart';
import 'templates.dart';
import 'theme.dart';
import 'widgets.dart';

/// Xatırlatma seçiləndə bildiriş icazəsi yoxdursa, dərhal istəyir.
Future<void> ensureNotifications(BuildContext context) async {
  if (await Platform.notificationsAllowed()) return;
  final ok = await reminders.enable();
  if (!ok && context.mounted) {
    toast(context, 'Bildiriş icazəsi verilmədi. Profil bölməsindən aça bilərsiniz.');
  }
}

Future<String?> pickTime(BuildContext context, String? initial) async {
  final p = (initial ?? '09:00').split(':').map(int.parse).toList();
  final t = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: p[0], minute: p[1]),
    builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: child!),
  );
  return t == null ? null : '${two(t.hour)}:${two(t.minute)}';
}

Future<void> openEditor(BuildContext context, {Task? task, Habit? habit, String? date}) =>
    openSheet(context, (_) => _Editor(host: context, task: task, habit: habit, date: date));

class _Editor extends StatefulWidget {
  const _Editor({required this.host, this.task, this.habit, this.date});
  final BuildContext host;
  final Task? task;
  final Habit? habit;
  final String? date;

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late bool _habit = widget.habit != null;
  late final _title = TextEditingController(text: widget.task?.title ?? widget.habit?.title ?? '');
  late String? _date = widget.task != null ? widget.task!.dueDate : (widget.date ?? store.today);
  late String? _time = widget.task?.dueTime ?? widget.habit?.remindTime;
  late bool _high = widget.task?.high ?? false;
  late bool _remind = widget.task?.remind ?? true;
  late List<int> _days = [...?widget.habit?.weekdays];
  String? _error;

  bool get _new => widget.task == null && widget.habit == null;

  @override
  void initState() {
    super.initState();
    if (_days.isEmpty) _days = [1, 2, 3, 4, 5, 6, 7];
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  bool get _past {
    if (_habit || _date == null || _time == null) return false;
    final d = parseKey(_date!), t = _time!.split(':').map(int.parse).toList();
    return !DateTime(d.year, d.month, d.day, t[0], t[1]).isAfter(store.clock());
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Ad boş ola bilməz.');
      return;
    }
    if (_habit && _days.isEmpty) {
      setState(() => _error = 'Ən azı bir gün seçin.');
      return;
    }
    final bool remind;
    if (_habit) {
      remind = _time != null;
      if (widget.habit case final h?) {
        await store.updateHabit(h, (x) => x
          ..title = title
          ..weekdays = _days
          ..remindTime = _time);
      } else {
        await store.addHabit(title: title, weekdays: _days, remindTime: _time);
      }
    } else {
      remind = _remind && _time != null && _date != null && !_past;
      if (widget.task case final t?) {
        await store.updateTask(t, (x) => x
          ..title = title
          ..dueDate = _date
          ..dueTime = _time
          ..high = _high
          ..remind = remind);
      } else {
        await store.addTask(title: title, date: _date, time: _time, high: _high, remind: remind);
      }
    }
    if (!mounted) return;
    Navigator.pop(context);
    if (remind && widget.host.mounted) await ensureNotifications(widget.host);
  }

  Future<void> _delete() async {
    if (widget.task case final t?) {
      Navigator.pop(context);
      await store.deleteTask(t);
      return;
    }
    final h = widget.habit!;
    if (await confirm(context, 'Vərdiş silinsin?', 'Bu gündən görünməyəcək, keçmiş günlərin statistikası qalacaq.', 'Sil')) {
      await store.archiveHabit(h);
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final today = store.today, tomorrow = addDays(today, 1);
    final custom = _date != null && _date != today && _date != tomorrow;
    Widget label(String t) => Padding(padding: const EdgeInsets.only(top: 18, bottom: 8), child: Text(t, style: TextStyle(color: p.muted, fontWeight: w7)));

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (_new)
        Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Pick('Tapşırıq', on: !_habit, onTap: () => setState(() => _habit = false)),
          Pick('Vərdiş', on: _habit, onTap: () => setState(() => _habit = true)),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.of(widget.host).push(MaterialPageRoute<void>(builder: (_) => const TemplatesScreen()));
            },
            child: const Text('Şablonlar'),
          ),
        ])
      else
        Text(_habit ? 'Vərdişi dəyiş' : 'Tapşırığı dəyiş', style: const TextStyle(fontWeight: w9, fontSize: 21)),
      const SizedBox(height: 14),
      TextField(
        controller: _title,
        autofocus: _new,
        maxLength: 200,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        onChanged: (_) => _error == null ? null : setState(() => _error = null),
        style: const TextStyle(fontSize: 18, fontWeight: w7),
        decoration: InputDecoration(hintText: _habit ? 'Hansı vərdişi qurmaq istəyirsən?' : 'Nə etmək lazımdır?', errorText: _error, counterText: ''),
      ),
      if (!_habit) ...[
        label('Tarix'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          Pick('Bu gün', on: _date == today, onTap: () => setState(() => _date = today)),
          Pick('Sabah', on: _date == tomorrow, onTap: () => setState(() => _date = tomorrow)),
          Pick(custom ? shortLabel(_date!) : 'Seç', icon: Icons.calendar_today_rounded, on: custom, onTap: () async {
            final d = await showDatePicker(context: context, initialDate: parseKey(_date ?? today), firstDate: DateTime(2020), lastDate: DateTime(2100));
            if (d != null && mounted) setState(() => _date = keyOf(d));
          }),
          Pick('Tarixsiz', on: _date == null, onTap: () => setState(() => _date = null)),
        ]),
      ] else ...[
        label('Hansı günlər'),
        Row(children: [
          for (var d = 1; d <= 7; d++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: d < 7 ? 5 : 0),
                child: Pick(weekdaysShort[d - 1], square: true, on: _days.contains(d), onTap: () => setState(() {
                  _days = _days.contains(d) ? _days.where((x) => x != d).toList() : ([..._days, d]..sort());
                  _error = null;
                })),
              ),
            ),
        ]),
      ],
      label(_habit ? 'Xatırlatma saatı' : 'Saat'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        Pick(_time ?? 'Saat seç', icon: Icons.schedule_rounded, on: _time != null, onTap: () async {
          final t = await pickTime(context, _time);
          if (t != null && mounted) setState(() => _time = t);
        }),
        if (_time != null) Pick('Saatsız', on: false, onTap: () => setState(() => _time = null)),
        if (!_habit) Pick('Vacib', icon: Icons.flag_rounded, on: _high, onTap: () => setState(() => _high = !_high)),
      ]),
      if (!_habit && _time != null && _date != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: _past
              ? Text('Bu vaxt artıq keçib, xatırlatma gəlməyəcək.', style: TextStyle(color: p.coral, fontWeight: w7))
              : MergeSemantics(
                  child: Row(children: [
                    const Expanded(child: Text('Vaxtı çatanda bildiriş göndər', style: TextStyle(fontWeight: w7, fontSize: 16))),
                    Switch(value: _remind, onChanged: (v) => setState(() => _remind = v)),
                  ]),
                ),
        ),
      const SizedBox(height: 22),
      Row(children: [
        if (!_new) ...[
          TextButton(style: TextButton.styleFrom(foregroundColor: p.coral), onPressed: _delete, child: const Text('Sil')),
          const SizedBox(width: 8),
        ],
        Expanded(child: FilledButton(onPressed: _save, child: Text(_new ? 'Əlavə et' : 'Yadda saxla'))),
      ]),
    ]);
  }
}

Future<void> openGoalEditor(BuildContext context, {Goal? goal}) => openSheet(context, (_) => _GoalEditor(goal));

class _GoalEditor extends StatefulWidget {
  const _GoalEditor(this.goal);
  final Goal? goal;
  @override
  State<_GoalEditor> createState() => _GoalEditorState();
}

class _GoalEditorState extends State<_GoalEditor> {
  late final _title = TextEditingController(text: widget.goal?.title);
  late final _target = TextEditingController(text: widget.goal?.target.toString());
  late final _unit = TextEditingController(text: widget.goal?.unit);
  String? _titleError, _targetError;

  @override
  void dispose() {
    _title.dispose();
    _target.dispose();
    _unit.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final n = int.tryParse(_target.text.trim()) ?? 0;
    setState(() {
      _titleError = _title.text.trim().isEmpty ? 'Hədəfin adını yazın.' : null;
      _targetError = n < 1 || n > 100000 ? '1 – 100000 arası' : null;
    });
    if (_titleError != null || _targetError != null) return;
    if (widget.goal case final g?) {
      await store.updateGoal(g, title: _title.text, target: n, unit: _unit.text);
    } else {
      await store.addGoal(title: _title.text, target: n, unit: _unit.text);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final g = widget.goal;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(g == null ? 'Yeni hədəf' : 'Hədəfi dəyiş', style: const TextStyle(fontWeight: w9, fontSize: 21)),
      const SizedBox(height: 14),
      if (g == null) ...[
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in goalTemplates)
            Pick(t.title, on: _title.text == t.title, onTap: () => setState(() {
              _title.text = t.title;
              _target.text = '${t.target}';
              _unit.text = t.unit;
              _titleError = _targetError = null;
            })),
        ]),
        const SizedBox(height: 16),
      ],
      TextField(
        controller: _title,
        maxLength: 80,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) => setState(() => _titleError = null),
        style: const TextStyle(fontSize: 18, fontWeight: w7),
        decoration: InputDecoration(hintText: 'Nəyə çatmaq istəyirsən?', errorText: _titleError, counterText: ''),
      ),
      const SizedBox(height: 12),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: TextField(controller: _target, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Say', errorText: _targetError))),
        const SizedBox(width: 12),
        Expanded(child: TextField(controller: _unit, maxLength: 16, decoration: const InputDecoration(labelText: 'Vahid (kitab, gün)', counterText: ''))),
      ]),
      const SizedBox(height: 22),
      Row(children: [
        if (g != null) ...[
          TextButton(
            style: TextButton.styleFrom(foregroundColor: p.coral),
            onPressed: () async {
              if (await confirm(context, 'Hədəf silinsin?', '“${g.title}” və onun irəliləyişi silinəcək.', 'Sil')) {
                await store.deleteGoal(g);
                if (context.mounted) Navigator.pop(context);
              }
            },
            child: const Text('Sil'),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(child: FilledButton(onPressed: _save, child: Text(g == null ? 'Hədəf qoy' : 'Yadda saxla'))),
      ]),
    ]);
  }
}

import 'package:flutter/material.dart';

import '../dates.dart';
import '../editors.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

/// Təqvimdə seçilmiş gün: "+" düyməsi yeni tapşırığı ora əlavə edir.
final calendarDay = ValueNotifier<String?>(null);

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late String _sel = calendarDay.value ?? store.today;
  late DateTime _month = DateTime(parseKey(_sel).year, parseKey(_sel).month);

  void _pick(String k) => setState(() {
        _sel = calendarDay.value = k;
        final d = parseKey(k);
        _month = DateTime(d.year, d.month);
      });

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final today = store.today;
    final first = keyOf(_month);
    final lead = isoWeekday(first) - 1;
    final len = DateTime(_month.year, _month.month + 1, 0).day;
    final cells = ((lead + len) / 7).ceil() * 7;
    final start = addDays(first, -lead);
    final tasks = store.tasksOn(_sel), habits = store.habitsOn(_sel), st = store.dayStats(_sel);

    return ListView(padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 14, 16, 24), children: [
      Row(children: [
        Expanded(child: Text('${months[_month.month - 1]} ${_month.year}', style: const TextStyle(fontWeight: w9, fontSize: 28))),
        IconButton(tooltip: 'Əvvəlki ay', onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)), icon: const Icon(Icons.chevron_left_rounded, size: 30)),
        IconButton(tooltip: 'Növbəti ay', onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1)), icon: const Icon(Icons.chevron_right_rounded, size: 30)),
      ]),
      const SizedBox(height: 12),
      FlatCard(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Row(children: [
            for (final w in weekdaysShort)
              Expanded(child: Center(child: Text(w, textScaler: TextScaler.noScaling, style: TextStyle(color: p.muted, fontWeight: w7, fontSize: 14)))),
          ]),
          const SizedBox(height: 6),
          for (var r = 0; r < cells; r += 7)
            Row(children: [
              for (var c = 0; c < 7; c++) Expanded(child: _day(context, addDays(start, r + c), today)),
            ]),
        ]),
      ),
      if (_sel != today || _month.month != parseKey(today).month)
        Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => _pick(today), child: const Text('Bu günə qayıt'))),
      SectionTitle(longLabel(_sel), trailing: st.total > 0 ? Count('${st.done} / ${st.total}') : null),
      if (tasks.isEmpty && habits.isEmpty)
        FlatCard(child: Text(_sel.compareTo(today) < 0 ? 'Bu gün üçün qeyd yoxdur.' : 'Hələ plan yoxdur. Aşağıdakı + ilə əlavə et.', style: TextStyle(color: p.muted, fontSize: 16))),
      for (final t in tasks) TaskTile(t, key: ValueKey(t.id), onEdit: () => openEditor(context, task: t)),
      for (final h in habits) HabitTile(h, _sel, key: ValueKey(h.id), onEdit: () => openEditor(context, habit: h)),
    ]);
  }

  /// Günün rəngi onun necə keçdiyini göstərir: tam gün günəş, yarımçıq gün açıq sarı.
  Widget _day(BuildContext context, String k, String today) {
    final p = Pal.of(context);
    final d = parseKey(k);
    final st = store.dayStats(k);
    final past = k.compareTo(today) <= 0;
    final sel = k == _sel;
    final Color bg = sel ? p.blue : (past && st.full ? Pal.sun : (past && st.done > 0 ? p.sunSoft : Colors.transparent));
    final Color fg = sel ? p.onBlue : (past && st.full ? Pal.night : (d.month == _month.month ? p.ink : p.muted));
    return Semantics(
      button: true,
      selected: sel,
      label: '${longLabel(k)}${st.total > 0 ? ', ${st.done} / ${st.total}' : ''}',
      excludeSemantics: true,
      child: InkResponse(
        onTap: () => _pick(k),
        radius: 26,
        child: Container(
          height: 46,
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('${d.day}', textScaler: TextScaler.noScaling, style: TextStyle(color: fg, fontWeight: k == today ? w9 : w7, fontSize: 16, height: 1.1, decoration: k == today ? TextDecoration.underline : null, decorationColor: fg, decorationThickness: 2)),
            const SizedBox(height: 3),
            Container(width: 6, height: 6, decoration: BoxDecoration(color: !past && st.total > 0 ? (sel ? p.onBlue : p.blue) : Colors.transparent, shape: BoxShape.circle)),
          ]),
        ),
      ),
    );
  }
}

import 'dart:math';

import 'package:flutter/material.dart';

import '../dates.dart';
import '../models.dart';
import '../scenes.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});
  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  int _n = 7;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final today = store.today;
    final days = [for (var i = _n - 1; i >= 0; i--) (k: addDays(today, -i), s: store.dayStats(addDays(today, -i)))];
    final done = days.fold(0, (a, d) => a + d.s.done), total = days.fold(0, (a, d) => a + d.s.total);
    final full = days.where((d) => d.s.full).length;
    final best = store.bestWeekday;
    final habits = store.activeHabits;

    return ListView(padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 14, 16, 24), children: [
      const Text('Statistika', style: TextStyle(fontWeight: w9, fontSize: 28)),
      const SizedBox(height: 12),
      Row(children: [
        Pick('Son 7 gün', on: _n == 7, onTap: () => setState(() => _n = 7)),
        const SizedBox(width: 8),
        Pick('Son 30 gün', on: _n == 30, onTap: () => setState(() => _n = 30)),
      ]),
      const SizedBox(height: 14),
      FlatCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text.rich(TextSpan(children: [
            TextSpan(text: '$done', style: TextStyle(fontWeight: w9, fontSize: 34, color: p.blue)),
            TextSpan(text: ' iş tamamlandı', style: TextStyle(fontWeight: w7, fontSize: 17, color: p.ink)),
          ])),
          const SizedBox(height: 16),
          _Bars(days),
        ]),
      ),
      const SizedBox(height: 12),
      FlatCard(
        child: Column(children: [
          _row(p, 'Orta tamamlanma', total == 0 ? '–' : '${(done * 100 / total).round()}%'),
          _row(p, 'Tam bitən günlər', '$full'),
          _row(p, 'Ən məhsuldar gün', best == null ? '7 gündən sonra' : weekdays[best - 1]),
        ]),
      ),
      const SectionTitle('Vərdişlərin bağı'),
      if (habits.isEmpty)
        FlatCard(child: Text('Vərdiş əlavə et, seriya uzandıqca gülün böyüsün.', style: TextStyle(color: p.muted, fontSize: 16))),
      for (final h in habits) Padding(padding: const EdgeInsets.only(bottom: 8), child: _habit(p, h)),
    ]);
  }

  Widget _row(Pal p, String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          Expanded(child: Text(a, style: TextStyle(color: p.muted, fontSize: 16))),
          Text(b, style: const TextStyle(fontWeight: w9, fontSize: 16)),
        ]),
      );

  Widget _habit(Pal p, Habit h) {
    final s = store.streaks(h);
    return FlatCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
      child: Row(children: [
        SizedBox(width: 60, height: 72, child: CustomPaint(painter: PlantPainter(PlantPainter.levelOf(s.current)))),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(h.title, style: const TextStyle(fontWeight: w9, fontSize: 16.5)),
            Text('İndi ${s.current} gün, rekord ${s.best} gün', style: TextStyle(color: p.muted, fontSize: 15)),
          ]),
        ),
      ]),
    );
  }
}

class _Bars extends StatelessWidget {
  const _Bars(this.days);
  final List<({String k, DayStats s})> days;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final top = days.fold(1, (a, d) => max(a, d.s.done));
    final week = days.length == 7;
    return Semantics(
      label: days.map((d) => '${shortLabel(d.k)}: ${d.s.done}').join(', '),
      excludeSemantics: true,
      child: SizedBox(
        height: 160,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (i, d) in days.indexed)
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                if (week && d.s.done > 0) Text('${d.s.done}', textScaler: TextScaler.noScaling, style: const TextStyle(fontWeight: w9, fontSize: 14)),
                const SizedBox(height: 4),
                Container(
                  height: d.s.done == 0 ? 4 : 104 * d.s.done / top,
                  margin: EdgeInsets.symmetric(horizontal: week ? 6 : 1.2),
                  decoration: BoxDecoration(
                    color: d.s.done == 0 ? p.line : (d.s.full ? Pal.sun : const Color(0xFF6D8FF5)),
                    borderRadius: BorderRadius.circular(week ? 8 : 3),
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 18,
                  child: week || (days.length - 1 - i) % 7 == 0
                      ? OverflowBox(
                          maxWidth: 40,
                          child: Text(
                            week ? weekdaysShort[isoWeekday(d.k) - 1] : '${parseKey(d.k).day}',
                            textAlign: TextAlign.center,
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(color: p.muted, fontSize: 13, fontWeight: w7),
                          ),
                        )
                      : null,
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}

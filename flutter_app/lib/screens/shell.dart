import 'dart:async';

import 'package:flutter/material.dart';

import '../editors.dart';
import '../models.dart';
import '../reminders.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'calendar_screen.dart';
import 'goals_screen.dart';
import 'share_screen.dart';
import 'stats_screen.dart';
import 'today_screen.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int _tab = 0;
  String _day = store.today;
  Timer? _clock;

  static const _tabs = [
    (Icons.wb_sunny_rounded, 'Bu gün'),
    (Icons.calendar_month_rounded, 'Təqvim'),
    (Icons.flag_rounded, 'Hədəflər'),
    (Icons.bar_chart_rounded, 'Statistika'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    store.addListener(_onStore);
    _clock = Timer.periodic(const Duration(seconds: 30), (_) => _checkDay());
    WidgetsBinding.instance.addPostFrameCallback((_) => _carry());
  }

  @override
  void dispose() {
    _clock?.cancel();
    store.removeListener(_onStore);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkDay();
      reminders.sync();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      reminders.sync(); // gözləyən dəyişikliklər tətbiq bağlanmazdan əvvəl alarma çevrilir
    }
  }

  void _checkDay() {
    if (_day == store.today || !mounted) return;
    setState(() => _day = store.today);
    calendarDay.value = null;
    _carry();
  }

  /// Günün son işi bitəndə paylaşım ekranı bir dəfə açılır.
  void _onStore() {
    if (_tab != 0 || !store.dayStats(store.today).full || store.celebratedDay == store.today) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
      final st = store.dayStats(store.today);
      if (st.total < 2 || !store.claimCelebration()) return; // tək iş üçün ekranı kəsmirik
      await Future<void>.delayed(const Duration(milliseconds: 1100)); // günəşin qalxması görünsün
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? false) && store.dayStats(store.today).full) openShare(context, Win.day(store.dayStats(store.today)));
    });
  }

  Future<void> _carry() async {
    if (!mounted) return;
    final late = store.autoCarry();
    if (late.isEmpty) return;
    await openSheet<void>(context, (_) => _CarrySheet(late));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) => PopScope(
          canPop: _tab == 0,
          onPopInvokedWithResult: (did, _) {
            if (!did) setState(() => _tab = 0);
          },
          child: Scaffold(
            body: switch (_tab) {
              0 => const TodayScreen(),
              1 => const CalendarScreen(),
              2 => const GoalsScreen(),
              _ => const StatsScreen(),
            },
            bottomNavigationBar: _bar(context),
          ),
        ),
      );

  Widget _bar(BuildContext context) {
    final p = Pal.of(context);
    Widget tab(int i) => Expanded(
          child: Semantics(
            button: true,
            selected: _tab == i,
            child: InkResponse(
              onTap: () => setState(() => _tab = i),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(_tabs[i].$1, size: 27, color: _tab == i ? p.blue : p.muted),
                const SizedBox(height: 2),
                Text(_tabs[i].$2, maxLines: 1, textScaler: TextScaler.noScaling, style: TextStyle(fontSize: 12.5, fontWeight: w7, color: _tab == i ? p.blue : p.muted)),
              ]),
            ),
          ),
        );
    return Material(
      color: p.card,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 70,
          child: Row(children: [
            tab(0),
            tab(1),
            Semantics(
              button: true,
              label: _tab == 2 ? 'Yeni hədəf' : 'Yeni tapşırıq və ya vərdiş',
              excludeSemantics: true,
              child: Material(
                key: const Key('add'),
                color: const Color(0xFFF2603C),
                borderRadius: BorderRadius.circular(20),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    if (_tab == 2) {
                      openGoalEditor(context);
                    } else {
                      final d = calendarDay.value;
                      openEditor(context, date: _tab == 1 && d != null && d.compareTo(store.today) >= 0 ? d : null);
                    }
                  },
                  child: const SizedBox(width: 56, height: 52, child: Icon(Icons.add_rounded, color: Colors.white, size: 34)),
                ),
              ),
            ),
            tab(2),
            tab(3),
          ]),
        ),
      ),
    );
  }
}

class _CarrySheet extends StatefulWidget {
  const _CarrySheet(this.tasks);
  final List<Task> tasks;
  @override
  State<_CarrySheet> createState() => _CarrySheetState();
}

class _CarrySheetState extends State<_CarrySheet> {
  late final Map<Task, int> _choice = {for (final t in widget.tasks) t: 0};

  Future<void> _ok() async {
    Navigator.pop(context);
    for (final e in _choice.entries) {
      if (e.value == 1) await store.updateTask(e.key, (t) => t.dueDate = null);
      if (e.value == 2) await store.deleteTask(e.key);
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        const Text('Əvvəlki gündən qalanlar', style: TextStyle(fontWeight: w9, fontSize: 21)),
        const SizedBox(height: 4),
        Text('Bu işlər bu günə keçirildi. İstəsən, dəyiş.', style: TextStyle(color: Pal.of(context).muted, fontSize: 16)),
        for (final t in widget.tasks)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.title, style: const TextStyle(fontWeight: w7, fontSize: 16.5)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final (i, l) in ['Bu gün', 'Tarixsiz', 'Sil'].indexed) Pick(l, on: _choice[t] == i, onTap: () => setState(() => _choice[t] = i)),
              ]),
            ]),
          ),
        const SizedBox(height: 22),
        FilledButton(onPressed: _ok, child: const Text('Hazırdır')),
      ]);
}

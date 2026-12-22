import 'package:flutter/material.dart';

import '../editors.dart';
import '../models.dart';
import '../scenes.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'share_screen.dart';

class GoalsScreen extends StatelessWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final goals = store.goalList;
    return ListView(padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 14, 16, 24), children: [
      const Text('Hədəflər', style: TextStyle(fontWeight: w9, fontSize: 28)),
      const SizedBox(height: 14),
      if (goals.isEmpty)
        FlatCard(
          padding: EdgeInsets.zero,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(height: 200, child: CustomPaint(painter: GoalScenePainter(0, dark: p.dark))),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('Zirvəni seç', style: TextStyle(fontWeight: w9, fontSize: 21)),
                const SizedBox(height: 4),
                Text('Hər addımı qeyd et, hədəfə çatanda bunu Instagramda paylaş.', style: TextStyle(color: p.muted, fontSize: 16)),
                const SizedBox(height: 16),
                FilledButton(onPressed: () => openGoalEditor(context), child: const Text('Hədəf qoy')),
              ]),
            ),
          ]),
        ),
      for (final g in goals) Padding(key: ValueKey(g.id), padding: const EdgeInsets.only(bottom: 14), child: _GoalCard(g)),
    ]);
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard(this.g);
  final Goal g;

  void _step(BuildContext context, int by) {
    if (store.setGoalProgress(g, g.current + by)) openShare(context, Win.goal(g));
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return FlatCard(
      padding: EdgeInsets.zero,
      onTap: () => openGoalEditor(context, goal: g),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: 150,
          child: AnimatedScene(value: g.ratio, label: '${g.current} / ${g.target}', builder: (v) => GoalScenePainter(v, dark: p.dark, party: g.done)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 12, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(g.title, style: const TextStyle(fontWeight: w9, fontSize: 18, height: 1.25)),
            const SizedBox(height: 4),
            Row(children: [
              Expanded(
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: '${g.current}', style: TextStyle(fontWeight: w9, fontSize: 24, color: g.done ? p.leaf : p.blue)),
                  TextSpan(text: ' / ${g.target} ${g.unit}', style: TextStyle(fontWeight: w7, fontSize: 16, color: p.muted)),
                ])),
              ),
              if (g.current > 0)
                IconButton(tooltip: 'Bir addım geri', onPressed: () => _step(context, -1), icon: Icon(Icons.remove_rounded, color: p.muted)),
              if (g.done)
                FilledButton(onPressed: () => openShare(context, Win.goal(g)), child: const Text('Paylaş'))
              else
                FilledButton(onPressed: () => _step(context, 1), child: const Text('+1')),
            ]),
          ]),
        ),
      ]),
    );
  }
}

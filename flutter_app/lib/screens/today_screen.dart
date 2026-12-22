import 'package:flutter/material.dart';

import '../dates.dart';
import '../editors.dart';
import '../models.dart';
import '../scenes.dart';
import '../store.dart';
import '../templates.dart';
import '../theme.dart';
import '../widgets.dart';
import 'profile_screen.dart';
import 'share_screen.dart';
import 'templates_screen.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final k = store.today;
    final st = store.dayStats(k);
    final tasks = store.tasksOn(k), habits = store.habitsOn(k), inbox = store.inbox;
    final top = MediaQuery.paddingOf(context).top;

    return ListView(padding: EdgeInsets.zero, children: [
      SizedBox(
        height: 300 + top,
        child: Stack(children: [
          Positioned.fill(
            child: AnimatedScene(
              value: st.ratio,
              label: 'Gün ${st.pct}% tamamlanıb',
              builder: (v) => DayScenePainter(v, dark: p.dark),
            ),
          ),
          Positioned(left: 20, right: 12, top: top + 10, child: _Header(st, k)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (st.full)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: FlatCard(
                color: Pal.sun,
                onTap: () => openShare(context, Win.day(st)),
                child: const Row(children: [
                  Expanded(child: Text('Günün bütün işləri bitdi. Dostlarına göstər!', style: TextStyle(color: Pal.night, fontWeight: w9, fontSize: 17, height: 1.25))),
                  SizedBox(width: 12),
                  Icon(Icons.ios_share_rounded, color: Pal.night),
                ]),
              ),
            ),
          if (store.isEmpty) ...[
            const SizedBox(height: 18),
            SizedBox(height: 130, child: CustomPaint(painter: RestPainter())),
            const SizedBox(height: 6),
            const Text('Günəş hələ yatır', textAlign: TextAlign.center, style: TextStyle(fontWeight: w9, fontSize: 21)),
            Text('İş əlavə et və tamamladıqca onu qaldır.', textAlign: TextAlign.center, style: TextStyle(color: p.muted, fontSize: 16)),
          ] else ...[
            SectionTitle('Tapşırıqlar', trailing: tasks.isEmpty ? null : Count('${tasks.where((t) => t.done).length} / ${tasks.length}')),
            if (tasks.isEmpty) const _Hint('Bu gün üçün tapşırıq yoxdur.'),
            for (final t in tasks) TaskTile(t, key: ValueKey(t.id), onEdit: () => openEditor(context, task: t)),
            SectionTitle('Vərdişlər', trailing: habits.isEmpty ? null : Count('${habits.where((h) => store.habitDone(h, k)).length} / ${habits.length}')),
            if (habits.isEmpty) const _Hint('Bu gün üçün vərdiş yoxdur.'),
            for (final h in habits) HabitTile(h, k, key: ValueKey(h.id), onEdit: () => openEditor(context, habit: h)),
          ],
          if (inbox.isNotEmpty) ...[
            SectionTitle('Tarixsiz', trailing: Count('${inbox.length}')),
            for (final t in inbox)
              TaskTile(
                t,
                key: ValueKey(t.id),
                onEdit: () => openEditor(context, task: t),
                trailing: TextButton(onPressed: () => store.updateTask(t, (x) => x.dueDate = k), child: const Text('Bu günə')),
              ),
          ],
          SectionTitle(
            'Hazır şablonlar',
            trailing: TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const TemplatesScreen())),
              child: const Text('Hamısı'),
            ),
          ),
          SizedBox(
            height: 100 + MediaQuery.textScalerOf(context).scale(56),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: templatePacks.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, i) => SizedBox(width: 150, child: PackCard(templatePacks[i])),
            ),
          ),
        ]),
      ),
    ]);
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);
  final String text;
  @override
  Widget build(BuildContext context) =>
      FlatCard(child: Text(text, style: TextStyle(color: Pal.of(context).muted, fontSize: 16)));
}

class _Header extends StatelessWidget {
  const _Header(this.st, this.day);
  final DayStats st;
  final String day;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final ink = p.dark ? Colors.white : Pal.night;
    final a = store.active!;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(longLabel(day), style: TextStyle(color: ink, fontWeight: w7, fontSize: 16)),
          Text(
            st.total == 0 ? 'Plan yoxdur' : '${st.pct}%',
            style: TextStyle(color: ink, fontWeight: w9, fontSize: st.total == 0 ? 30 : 46, height: 1.1, letterSpacing: -1),
          ),
          if (st.total > 0) Text('${st.done} / ${st.total} iş tamam', style: TextStyle(color: ink, fontWeight: w7, fontSize: 16)),
        ]),
      ),
      Semantics(
        button: true,
        label: 'Profil: ${a.name}',
        excludeSemantics: true,
        child: InkResponse(
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ProfileScreen())),
          child: Padding(padding: const EdgeInsets.all(6), child: Avatar(a, size: 44)),
        ),
      ),
    ]);
  }
}

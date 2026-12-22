import 'package:flutter/material.dart';

import '../dates.dart';
import '../editors.dart';
import '../scenes.dart';
import '../store.dart';
import '../templates.dart';
import '../theme.dart';
import '../widgets.dart';

class TemplatesScreen extends StatelessWidget {
  const TemplatesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: Pal.of(context).bg,
          surfaceTintColor: Colors.transparent,
          title: const Text('Hazır şablonlar', style: TextStyle(fontWeight: w9, fontSize: 22)),
        ),
        body: GridView.builder(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + MediaQuery.paddingOf(context).bottom),
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 240,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: 124 + MediaQuery.textScalerOf(context).scale(56),
          ),
          itemCount: templatePacks.length,
          itemBuilder: (_, i) => PackCard(templatePacks[i]),
        ),
      );
}

class PackCard extends StatelessWidget {
  const PackCard(this.pack, {super.key});
  final TemplatePack pack;

  @override
  Widget build(BuildContext context) => FlatCard(
        padding: EdgeInsets.zero,
        onTap: () => openPack(context, pack),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: CustomPaint(painter: PackPainter(pack.art))),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(pack.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: w9, fontSize: 16)),
              Text('${pack.items.length} şablon', maxLines: 1, style: TextStyle(color: Pal.of(context).muted, fontSize: 14)),
            ]),
          ),
        ]),
      );
}

Future<void> openPack(BuildContext context, TemplatePack pack) => openSheet(context, (_) => _PackSheet(context, pack));

class _PackSheet extends StatefulWidget {
  const _PackSheet(this.host, this.pack);
  final BuildContext host;
  final TemplatePack pack;
  @override
  State<_PackSheet> createState() => _PackSheetState();
}

class _PackSheetState extends State<_PackSheet> {
  late final Set<TemplateItem> _picked = {...widget.pack.items};
  bool _tomorrow = false;

  Future<void> _add() async {
    final now = store.clock();
    final nowTime = '${two(now.hour)}:${two(now.minute)}';
    final date = _tomorrow ? addDays(store.today, 1) : store.today;
    final items = widget.pack.items.where(_picked.contains).toList();
    var remind = false;
    for (final t in items) {
      if (t.habit) {
        await store.addHabit(title: t.title, weekdays: t.days, remindTime: t.time);
        remind |= t.time != null;
      } else {
        // Saatı bu gün üçün artıq keçibsə, tapşırıq saatsız əlavə olunur
        final time = !_tomorrow && t.time != null && t.time!.compareTo(nowTime) <= 0 ? null : t.time;
        await store.addTask(title: t.title, date: date, time: time, high: t.high, remind: time != null);
        remind |= time != null;
      }
    }
    if (!mounted) return;
    Navigator.pop(context);
    if (!widget.host.mounted) return;
    toast(widget.host, '${items.length} şablon əlavə edildi');
    if (remind) await ensureNotifications(widget.host);
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        ClipRRect(borderRadius: BorderRadius.circular(16), child: SizedBox(width: 64, height: 64, child: CustomPaint(painter: PackPainter(widget.pack.art)))),
        const SizedBox(width: 14),
        Expanded(child: Text(widget.pack.title, style: const TextStyle(fontWeight: w9, fontSize: 22))),
      ]),
      const SizedBox(height: 12),
      for (final t in widget.pack.items)
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => _picked.contains(t) ? _picked.remove(t) : _picked.add(t)),
          child: Row(children: [
            CheckBtn(done: _picked.contains(t), label: t.title, onTap: () => setState(() => _picked.contains(t) ? _picked.remove(t) : _picked.add(t))),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.title, style: const TextStyle(fontWeight: w7, fontSize: 16)),
                  Text([t.habit ? 'Vərdiş, ${azLower(weekdaysLabel(t.days))}' : 'Tapşırıq', ?t.time].join(' · '), style: TextStyle(color: p.muted, fontSize: 14)),
                ]),
              ),
            ),
          ]),
        ),
      if (widget.pack.items.any((t) => !t.habit && _picked.contains(t)))
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(children: [
            Expanded(child: Text('Tapşırıqlar hansı günə?', style: TextStyle(color: p.muted, fontWeight: w7))),
            Pick('Bu gün', on: !_tomorrow, onTap: () => setState(() => _tomorrow = false)),
            const SizedBox(width: 8),
            Pick('Sabah', on: _tomorrow, onTap: () => setState(() => _tomorrow = true)),
          ]),
        ),
      const SizedBox(height: 18),
      FilledButton(onPressed: _picked.isEmpty ? null : _add, child: Text(_picked.isEmpty ? 'Ən azı birini seçin' : '${_picked.length} şablonu əlavə et')),
    ]);
  }
}

import 'package:flutter/material.dart';

import 'dates.dart';
import 'models.dart';
import 'store.dart';
import 'theme.dart';

const w7 = FontWeight.w700;
const w9 = FontWeight.w900;

void toast(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 3)));

Future<bool> confirm(BuildContext context, String title, String text, String ok) async {
  final p = Pal.of(context);
  return await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title, style: const TextStyle(fontWeight: w9, fontSize: 21)),
          content: Text(text, style: TextStyle(color: p.muted, fontSize: 16)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Ləğv et')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: p.coral, foregroundColor: p.dark ? Pal.night : Colors.white),
              onPressed: () => Navigator.pop(c, true),
              child: Text(ok),
            ),
          ],
        ),
      ) ??
      false;
}

/// Klaviatura açılanda da görünən aşağı pəncərə.
Future<T?> openSheet<T>(BuildContext context, Widget Function(BuildContext) builder) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
        child: SafeArea(top: false, child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 24, 20, 20), child: builder(c))),
      ),
    );

class Avatar extends StatelessWidget {
  const Avatar(this.account, {super.key, this.size = 40});
  final Account account;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: accountColors[account.color % 5], shape: BoxShape.circle),
        child: Text(
          azUpper(account.name.characters.first),
          textScaler: TextScaler.noScaling,
          style: TextStyle(color: Colors.white, fontWeight: w9, fontSize: size * .46, height: 1.1),
        ),
      );
}

class FlatCard extends StatelessWidget {
  const FlatCard({super.key, required this.child, this.color, this.padding = const EdgeInsets.all(18), this.onTap});
  final Widget child;
  final Color? color;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: color ?? Pal.of(context).card,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(fontWeight: w9, fontSize: 19))),
          ?trailing,
        ]),
      );
}

class Count extends StatelessWidget {
  const Count(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Text(text, style: TextStyle(color: Pal.of(context).muted, fontWeight: w7, fontSize: 15));
}

/// Seçim düyməsi (tarix, gün, ölçü və s.)
class Pick extends StatelessWidget {
  const Pick(this.label, {super.key, required this.on, required this.onTap, this.icon, this.square = false});
  final String label;
  final bool on;
  final VoidCallback onTap;
  final IconData? icon;
  final bool square;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final fg = on ? p.onBlue : p.ink;
    return Semantics(
      selected: on,
      button: true,
      child: Material(
        color: on ? p.blue : p.bg,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 46),
            padding: EdgeInsets.symmetric(horizontal: square ? 2 : 14, vertical: 6),
            child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              if (icon != null) ...[Icon(icon, size: 19, color: fg), const SizedBox(width: 6)],
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.fade, softWrap: false, style: TextStyle(color: fg, fontWeight: w7, fontSize: 15))),
            ]),
          ),
        ),
      ),
    );
  }
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, required this.bg, required this.fg, this.icon});
  final String text;
  final Color bg, fg;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 4)],
          Text(text, style: TextStyle(color: fg, fontWeight: w7, fontSize: 13)),
        ]),
      );
}

class CheckBtn extends StatelessWidget {
  const CheckBtn({super.key, required this.done, required this.onTap, required this.label, this.round = false});
  final bool done;
  final VoidCallback? onTap;
  final String label;
  final bool round;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Semantics(
      label: label,
      checked: done,
      button: true,
      excludeSemantics: true,
      onTap: onTap,
      child: InkResponse(
        onTap: onTap,
        radius: 26,
        child: SizedBox(
          width: 52,
          height: 52,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: done ? const Color(0xFF1F9D63) : p.bg,
                border: Border.all(color: done ? const Color(0xFF1F9D63) : p.muted.withValues(alpha: onTap == null ? .25 : .6), width: 2.5),
                borderRadius: BorderRadius.circular(round ? 15 : 10),
              ),
              child: done ? const Icon(Icons.check_rounded, size: 21, color: Colors.white) : null,
            ),
          ),
        ),
      ),
    );
  }
}

class TaskTile extends StatelessWidget {
  const TaskTile(this.task, {super.key, required this.onEdit, this.trailing});
  final Task task;
  final VoidCallback onEdit;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final t = task;
    final meta = [
      if (t.dueTime != null) Tag(t.dueTime!, icon: t.remind ? Icons.notifications_active_rounded : Icons.schedule_rounded, bg: p.blueSoft, fg: p.blue),
      if (t.high) Tag('Vacib', bg: p.coralSoft, fg: p.coral),
      if (t.carryCount >= 3 && !t.done) Tag('${t.carryCount} dəfə keçirilib', bg: p.sunSoft, fg: p.ink),
    ];
    return _Tile(
      check: CheckBtn(done: t.done, onTap: () => store.toggleTask(t), label: t.title),
      title: t.title,
      done: t.done,
      meta: meta,
      onTap: onEdit,
      trailing: trailing,
    );
  }
}

class HabitTile extends StatelessWidget {
  const HabitTile(this.habit, this.day, {super.key, required this.onEdit});
  final Habit habit;
  final String day;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final h = habit;
    final done = store.habitDone(h, day);
    final s = store.streaks(h);
    return _Tile(
      check: CheckBtn(done: done, round: true, onTap: day.compareTo(store.today) > 0 ? null : () => store.toggleHabit(h, day), label: h.title),
      title: h.title,
      done: done,
      meta: [
        if (h.remindTime != null) Tag(h.remindTime!, icon: Icons.notifications_active_rounded, bg: p.blueSoft, fg: p.blue),
        Tag(weekdaysLabel(h.weekdays), bg: p.bg, fg: p.muted),
        if (s.current > 0) Tag('${s.current} gün ardıcıl', bg: p.leafSoft, fg: p.leaf),
      ],
      onTap: onEdit,
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.check, required this.title, required this.done, required this.meta, required this.onTap, this.trailing});
  final Widget check;
  final String title;
  final bool done;
  final List<Widget> meta;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: FlatCard(
        padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
        onTap: onTap,
        child: Row(children: [
          check,
          const SizedBox(width: 2),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: w7,
                    fontSize: 16.5,
                    height: 1.25,
                    color: done ? p.muted : p.ink,
                    decoration: done ? TextDecoration.lineThrough : null,
                    decorationColor: p.muted,
                  ),
                ),
                if (meta.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Wrap(spacing: 6, runSpacing: 6, children: meta)),
              ]),
            ),
          ),
          ?trailing,
        ]),
      ),
    );
  }
}

/// Bir sətirlik ad forması: xəta mətnin altında göstərilir.
class NameForm extends StatefulWidget {
  const NameForm({super.key, required this.button, required this.onSave, this.initial = '', this.hint = 'Məsələn, Aysel', this.autofocus = true});
  final String button;
  final String initial;
  final String hint;
  final bool autofocus;
  final Future<void> Function(String) onSave;

  @override
  State<NameForm> createState() => _NameFormState();
}

class _NameFormState extends State<NameForm> {
  late final _c = TextEditingController(text: widget.initial);
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (_busy) return;
    _busy = true;
    try {
      await widget.onSave(_c.text);
    } on StoreError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
    _busy = false;
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
          controller: _c,
          autofocus: widget.autofocus,
          maxLength: Store.nameMax,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          onChanged: (_) => _error == null ? null : setState(() => _error = null),
          onSubmitted: (_) => _go(),
          style: const TextStyle(fontSize: 18, fontWeight: w7),
          decoration: InputDecoration(hintText: widget.hint, errorText: _error, counterText: ''),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: _go, child: Text(widget.button)),
      ]);
}

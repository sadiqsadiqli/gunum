import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../dates.dart';
import '../models.dart';
import '../platform.dart';
import '../scenes.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

/// Paylaşılan nailiyyət.
class Win {
  const Win.goal(Goal this.goal) : day = null;
  const Win.day(DayStats this.day) : goal = null;
  final Goal? goal;
  final DayStats? day;
}

void openShare(BuildContext context, Win win) =>
    Navigator.of(context).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => ShareScreen(win)));

class ShareScreen extends StatefulWidget {
  const ShareScreen(this.win, {super.key});
  final Win win;
  @override
  State<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends State<ShareScreen> {
  final _card = GlobalKey();
  bool _busy = false;

  Future<void> _share(bool instagram) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final box = _card.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await box.toImage(pixelRatio: 1080 / box.size.width);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      final png = data!.buffer.asUint8List();
      final res = await Platform.shareImage(png, instagram: instagram);
      if (res == 'missing' && mounted) {
        toast(context, 'Instagram bu telefonda tapılmadı. Başqa tətbiq seçin.');
        await Platform.shareImage(png, instagram: false);
      }
    } on PlatformException {
      if (mounted) toast(context, 'Paylaşmaq alınmadı. Yenidən cəhd edin.');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(tooltip: 'Bağla', onPressed: () => Navigator.pop(context), icon: Icon(Icons.close_rounded, color: p.ink, size: 28)),
            ),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 9 / 16,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    // Şəkil 1080×1920 ölçüdə hazırlanır; ekranda kiçildilmiş görünür
                    child: FittedBox(child: RepaintBoundary(key: _card, child: SizedBox(width: 360, height: 640, child: WinCard(widget.win)))),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: _busy ? null : () => _share(true), child: const Text('Instagramda paylaş'))),
            const SizedBox(height: 4),
            TextButton(onPressed: _busy ? null : () => _share(false), child: const Text('Başqa tətbiqdə paylaş')),
          ]),
        ),
      ),
    );
  }
}

/// Story ölçülü kart. Telefonun mövzusundan və şrift ölçüsündən asılı deyil.
class WinCard extends StatelessWidget {
  const WinCard(this.win, {super.key});
  final Win win;

  @override
  Widget build(BuildContext context) {
    final g = win.goal;
    final name = store.active?.name;
    const white = Colors.white;
    final big = g != null ? '${g.target}' : '100%';
    final unit = g != null ? (g.unit.isEmpty ? 'addım tamam' : '${g.unit} tamam') : 'gün tamam';
    final line = g != null ? g.title : '${win.day!.total} işin hamısı bitdi';
    return MediaQuery.withNoTextScaling(
      child: Material(
        color: const Color(0xFF2F5BEA),
        child: Stack(children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 330,
            child: CustomPaint(painter: g != null ? GoalScenePainter(1, party: true) : DayScenePainter(1)),
          ),
          Positioned(
            left: 28,
            right: 28,
            top: 56,
            height: 240,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(big, style: const TextStyle(color: Pal.sun, fontWeight: w9, fontSize: 108, height: 1, letterSpacing: -3)),
              ),
              Text(unit, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: white, fontWeight: w9, fontSize: 34, height: 1.15)),
              const SizedBox(height: 14),
              Flexible(child: Text(line, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: white, fontWeight: w7, fontSize: 20, height: 1.3))),
            ]),
          ),
          Positioned(
            left: 28,
            right: 28,
            bottom: 26,
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Flexible(child: Text(name == null ? shortLabel(store.today) : '$name, ${shortLabel(store.today)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: white, fontWeight: w7, fontSize: 15))),
              const SizedBox(width: 12),
              const Text('Günüm', style: TextStyle(color: white, fontWeight: w9, fontSize: 18)),
            ]),
          ),
        ]),
      ),
    );
  }
}

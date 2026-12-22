import 'dart:math';

import 'package:flutter/material.dart';

import 'templates.dart';
import 'theme.dart';

// Yastı 2D səhnələr. Hamısı kodla çəkilir, şəkil faylı yoxdur.
// Əsas personaj Günəşdir: gün irəlilədikcə təpənin arxasından qalxır və əhvalı dəyişir.

enum Mood { asleep, awake, happy }

const _ink = Pal.night;
const _sun = Pal.sun;
const _blush = Color(0x99F2603C);

Paint _fill(Color c) => Paint()..color = c;
Paint _line(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

/// Günəş personajı. [limbs] — qol və ayaqlar, [wave] — sağ əl yuxarıdadır.
void paintSun(Canvas canvas, Offset c, double r, Mood mood, {bool limbs = false, bool wave = false, double spin = 0}) {
  if (limbs) {
    final p = _line(_ink, r * .13);
    final shoe = _fill(const Color(0xFFF2603C));
    for (final d in [-1.0, 1.0]) {
      final hip = c + Offset(d * r * .38, r * .85);
      final foot = c + Offset(d * r * .46, r * 1.85);
      canvas.drawLine(hip, foot, p);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: foot + Offset(d * r * .14, r * .04), width: r * .58, height: r * .28), Radius.circular(r * .14)),
        shoe,
      );
      final up = wave && d > 0;
      final arm = Path()
        ..moveTo(c.dx + d * r * .9, c.dy + r * .25)
        ..quadraticBezierTo(c.dx + d * r * (up ? 1.75 : 1.5), c.dy + r * (up ? .35 : .4), c.dx + d * r * (up ? 1.85 : 1.35), c.dy + r * (up ? -.75 : 1.05));
      canvas.drawPath(arm, p);
      canvas.drawCircle(c + Offset(d * r * (up ? 1.85 : 1.35), r * (up ? -.75 : 1.05)), r * .15, _fill(_sun));
    }
  }
  final ray = _fill(_sun);
  final edge = _line(_sun, r * .08);
  for (var i = 0; i < 12; i++) {
    final a = pi * 2 * i / 12 + spin;
    Offset at(double ang, double d) => c + Offset(cos(ang) * d, sin(ang) * d);
    final tri = Path()..addPolygon([at(a - .17, r * 1.1), at(a, r * 1.4), at(a + .17, r * 1.1)], true);
    canvas
      ..drawPath(tri, ray)
      ..drawPath(tri, edge);
  }
  canvas.drawCircle(c, r, ray);

  final face = _line(_ink, r * .1);
  for (final d in [-1.0, 1.0]) {
    canvas.drawCircle(c + Offset(d * r * .64, r * .22), r * .13, _fill(_blush));
    final eye = c + Offset(d * r * .36, -r * .1);
    switch (mood) {
      case Mood.asleep:
        canvas.drawArc(Rect.fromCircle(center: eye, radius: r * .15), .2, pi - .4, false, face);
      case Mood.awake:
        canvas.drawOval(Rect.fromCenter(center: eye, width: r * .19, height: r * .28), _fill(_ink));
        canvas.drawCircle(eye + Offset(r * .03, -r * .06), r * .04, _fill(Colors.white));
      case Mood.happy:
        canvas.drawArc(Rect.fromCircle(center: eye + Offset(0, r * .06), radius: r * .16), pi + .2, pi - .4, false, face);
    }
  }
  final m = c + Offset(0, r * .26);
  switch (mood) {
    case Mood.asleep:
      canvas.drawOval(Rect.fromCenter(center: m + Offset(0, r * .12), width: r * .2, height: r * .16), _fill(_ink));
    case Mood.awake:
      canvas.drawArc(Rect.fromCenter(center: m, width: r * .6, height: r * .5), .25, pi - .5, false, face);
    case Mood.happy:
      final mouth = Path()
        ..moveTo(m.dx - r * .34, m.dy)
        ..quadraticBezierTo(m.dx, m.dy + r * .72, m.dx + r * .34, m.dy)
        ..close();
      canvas.drawPath(mouth, _fill(_ink));
      canvas.save();
      canvas.clipPath(mouth);
      canvas.drawCircle(m + Offset(0, r * .38), r * .18, _fill(const Color(0xFFF2603C)));
      canvas.restore();
  }
}

void _cloud(Canvas canvas, Offset c, double s, Color color) {
  final p = _fill(color);
  canvas
    ..drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: s * 2.4, height: s * .7), Radius.circular(s * .35)), p)
    ..drawCircle(c + Offset(-s * .35, -s * .3), s * .48, p)
    ..drawCircle(c + Offset(s * .35, -s * .2), s * .36, p);
}

void _tree(Canvas canvas, Offset base, double h, Color leaf) {
  canvas.drawRRect(
    RRect.fromRectAndRadius(Rect.fromLTWH(base.dx - h * .04, base.dy - h * .35, h * .08, h * .35), Radius.circular(h * .03)),
    _fill(const Color(0xFF7A4A2B)),
  );
  canvas.drawOval(Rect.fromCenter(center: base - Offset(0, h * .62), width: h * .42, height: h * .78), _fill(leaf));
}

void _house(Canvas canvas, Offset base, double s) {
  canvas.drawRect(Rect.fromLTWH(base.dx - s * .5, base.dy - s * .7, s, s * .7), _fill(const Color(0xFFFFF3E0)));
  canvas.drawPath(
    Path()..addPolygon([base + Offset(-s * .66, -s * .68), base + Offset(0, -s * 1.2), base + Offset(s * .66, -s * .68)], true),
    _fill(const Color(0xFFF2603C)),
  );
  canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(base.dx - s * .36, base.dy - s * .42, s * .26, s * .42), Radius.circular(s * .04)), _fill(const Color(0xFF2F5BEA)));
  canvas.drawRect(Rect.fromLTWH(base.dx + s * .08, base.dy - s * .5, s * .26, s * .24), _fill(_sun));
}

Path _hill(Size s, double left, double peak, double right, double at) => Path()
  ..moveTo(0, s.height * left)
  ..quadraticBezierTo(s.width * at, s.height * (peak * 2 - (left + right) / 2), s.width, s.height * right)
  ..lineTo(s.width, s.height)
  ..lineTo(0, s.height)
  ..close();

void _confetti(Canvas canvas, Size s, {double bottom = .6, int count = 34}) {
  const colors = [Color(0xFFF2603C), Color(0xFFFFC72C), Color(0xFF2F5BEA), Color(0xFFFFFFFF), Color(0xFFFF9EB5)];
  final rnd = Random(7);
  for (var i = 0; i < count; i++) {
    final c = Offset(rnd.nextDouble() * s.width, rnd.nextDouble() * s.height * bottom);
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(rnd.nextDouble() * pi);
    final w = s.shortestSide * (.018 + rnd.nextDouble() * .016);
    if (i.isEven) {
      canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: w * 1.6, height: w * .8), _fill(colors[i % 5]));
    } else {
      canvas.drawCircle(Offset.zero, w * .5, _fill(colors[i % 5]));
    }
    canvas.restore();
  }
}

/// Günün səhnəsi: günəşin hündürlüyü = günün tamamlanma faizi.
class DayScenePainter extends CustomPainter {
  DayScenePainter(this.progress, {this.dark = false});
  final double progress;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size;
    final p = progress.clamp(0.0, 1.0);
    final sky = dark
        ? Color.lerp(const Color(0xFF263463), const Color(0xFF3C6FB5), p)!
        : p < .5
            ? Color.lerp(const Color(0xFFFFCFBD), const Color(0xFFBFE4F7), p * 2)!
            : Color.lerp(const Color(0xFFBFE4F7), const Color(0xFF7FCBF2), (p - .5) * 2)!;
    canvas.drawRect(Offset.zero & s, _fill(sky));
    if (dark) {
      final rnd = Random(3);
      for (var i = 0; i < 16; i++) {
        canvas.drawCircle(Offset(rnd.nextDouble() * s.width, rnd.nextDouble() * s.height * .5), 1.2 + rnd.nextDouble(), _fill(const Color(0xFFDDE6FF).withValues(alpha: 1 - p * .8)));
      }
    }
    final cloud = dark ? const Color(0xFF5A76B8) : Colors.white;
    _cloud(canvas, Offset(s.width * (.14 + p * .05), s.height * .3), s.height * .085, cloud);
    _cloud(canvas, Offset(s.width * (.9 - p * .06), s.height * .2), s.height * .065, cloud);
    if (p >= 1) _confetti(canvas, s, bottom: .5);

    canvas.drawPath(_hill(s, .74, .62, .72, .28), _fill(dark ? const Color(0xFF2F6F68) : const Color(0xFF8FD3A6)));
    final r = s.height * .165;
    final sunC = Offset(s.width * .66, s.height * (.8 - .43 * p));
    paintSun(canvas, sunC, r, p >= 1 ? Mood.happy : (p > 0 ? Mood.awake : Mood.asleep), spin: p * .5);

    canvas.drawPath(_hill(s, .84, .74, .82, .72), _fill(dark ? const Color(0xFF1F7A56) : const Color(0xFF3DB27A)));
    _house(canvas, Offset(s.width * .2, s.height * .84), s.height * .17);
    _tree(canvas, Offset(s.width * .33, s.height * .85), s.height * .25, const Color(0xFF17824F));
    _tree(canvas, Offset(s.width * .9, s.height * .87), s.height * .3, const Color(0xFF17824F));
    _tree(canvas, Offset(s.width * .82, s.height * .88), s.height * .2, const Color(0xFF1F9D63));
    canvas.drawPath(_hill(s, .93, .87, .92, .4), _fill(dark ? const Color(0xFF14603F) : const Color(0xFF1F9D63)));
  }

  @override
  bool shouldRepaint(DayScenePainter o) => o.progress != progress || o.dark != dark;
}

/// Hədəf səhnəsi: günəş dağa qalxır, zirvədə bayraq var.
class GoalScenePainter extends CustomPainter {
  GoalScenePainter(this.ratio, {this.dark = false, this.party = false});
  final double ratio;
  final bool dark;
  final bool party;

  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, _fill(dark ? const Color(0xFF2B4A8C) : const Color(0xFFBFE4F7)));
    _cloud(canvas, Offset(s.width * .16, s.height * .26), s.height * .08, dark ? const Color(0xFF5A76B8) : Colors.white);
    if (party) _confetti(canvas, s, bottom: .62);
    final foot = Offset(s.width * .1, s.height * .95);
    final peak = Offset(s.width * .74, s.height * .34);
    canvas.drawPath(Path()..addPolygon([Offset(s.width * .3, s.height), Offset(s.width * .98, s.height * .55), Offset(s.width * 1.3, s.height)], true), _fill(const Color(0xFF6C86C9)));
    final right = Offset(s.width * 1.12, s.height);
    canvas.drawPath(Path()..addPolygon([foot, peak, right, Offset(s.width * .1, s.height)], true), _fill(const Color(0xFF4A66B0)));
    // qar
    Offset on(Offset a, Offset b, double t) => Offset.lerp(a, b, t)!;
    canvas.drawPath(
      Path()
        ..addPolygon([
          peak,
          on(peak, right, .2),
          on(peak, right, .14) + Offset(-s.width * .035, s.height * .06),
          on(peak, right, .1) + Offset(-s.width * .06, 0),
          on(peak, foot, .1) + Offset(s.width * .045, s.height * .07),
          on(peak, foot, .17),
        ], true),
      _fill(Colors.white),
    );
    // bayraq
    final pole = Offset(peak.dx, peak.dy - s.height * .27);
    canvas.drawLine(peak, pole, _line(_ink, s.height * .018));
    canvas.drawPath(Path()..addPolygon([pole, pole + Offset(s.height * .19, s.height * .06), pole + Offset(0, s.height * .12)], true), _fill(const Color(0xFFF2603C)));
    canvas.drawPath(_hill(s, .96, .9, .93, .5), _fill(const Color(0xFF1F9D63)));
    // qəhrəman yamacda: ayaqları dağın kənarındadır
    final r = s.height * .1;
    final t = ratio.clamp(0.0, 1.0);
    final at = on(foot + Offset(s.width * .06, -s.height * .09), peak - Offset(s.width * .035, -s.height * .03), t * .96);
    paintSun(canvas, at - Offset(r * .2, r * 1.75), r, t >= 1 ? Mood.happy : Mood.awake, limbs: true, wave: t >= 1);
  }

  @override
  bool shouldRepaint(GoalScenePainter o) => o.ratio != ratio || o.dark != dark || o.party != party;
}

/// Qarşılama: günəş əl edir.
class WelcomeScenePainter extends CustomPainter {
  WelcomeScenePainter({this.dark = false});
  final bool dark;

  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, _fill(dark ? const Color(0xFF2B4A8C) : const Color(0xFF7FCBF2)));
    final cloud = dark ? const Color(0xFF5A76B8) : Colors.white;
    final u = s.shortestSide;
    _cloud(canvas, Offset(s.width * .18, s.height * .3), u * .075, cloud);
    _cloud(canvas, Offset(s.width * .84, s.height * .22), u * .06, cloud);
    canvas.drawPath(_hill(s, .7, .6, .68, .25), _fill(const Color(0xFF8FD3A6)));
    canvas.drawPath(_hill(s, .84, .72, .8, .7), _fill(const Color(0xFF3DB27A)));
    _house(canvas, Offset(s.width * .17, s.height * .83), u * .15);
    _tree(canvas, Offset(s.width * .87, s.height * .84), u * .26, const Color(0xFF17824F));
    _tree(canvas, Offset(s.width * .78, s.height * .84), u * .17, const Color(0xFF1F9D63));
    canvas.drawPath(_hill(s, .92, .84, .92, .5), _fill(const Color(0xFF1F9D63)));
    final r = min(u * .16, s.height * .16);
    paintSun(canvas, Offset(s.width * .5, s.height * .9 - r * 1.95), r, Mood.happy, limbs: true, wave: true);
  }

  @override
  bool shouldRepaint(WelcomeScenePainter o) => o.dark != dark;
}

/// Boş siyahı: günəş buludun üstündə yatır.
class RestPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final c = Offset(s.width / 2, s.height * .5);
    final r = s.height * .27;
    paintSun(canvas, c, r, Mood.asleep);
    _cloud(canvas, c + Offset(-r * .2, r * 1.2), r * .95, const Color(0xFFBFE4F7));
    final z = _line(const Color(0xFF6C86C9), r * .09);
    for (final (x, y, k) in [(1.55, -.75, .32), (2.05, -1.25, .44)]) {
      final o = c + Offset(r * x, r * y);
      canvas.drawPath(
        Path()
          ..moveTo(o.dx, o.dy)
          ..relativeLineTo(r * k, 0)
          ..relativeLineTo(-r * k, r * k)
          ..relativeLineTo(r * k, 0),
        z,
      );
    }
  }

  @override
  bool shouldRepaint(RestPainter o) => false;
}

/// Vərdiş dibçəyi: seriya uzandıqca bitki böyüyür (0–4).
class PlantPainter extends CustomPainter {
  PlantPainter(this.level);
  final int level;

  static int levelOf(int streak) => streak <= 0 ? 0 : streak < 3 ? 1 : streak < 7 ? 2 : streak < 21 ? 3 : 4;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final base = Offset(w / 2, h * .64);
    final leaf = _fill(const Color(0xFF1F9D63));
    if (level > 0) {
      final top = Offset(w / 2, h * (.58 - .11 * level));
      canvas.drawLine(base, top, _line(const Color(0xFF17824F), w * .055));
      for (var i = 0; i < min(level, 3); i++) {
        final y = base.dy - h * (.06 + .12 * i);
        final d = i.isEven ? 1.0 : -1.0;
        canvas
          ..save()
          ..translate(w / 2 + d * w * .13, y - h * .04)
          ..rotate(-d * .5)
          ..drawOval(Rect.fromCenter(center: Offset.zero, width: w * .27, height: h * .12), leaf)
          ..restore();
      }
      if (level >= 3) {
        final r = w * (level == 4 ? .12 : .085);
        for (var i = 0; i < 6; i++) {
          final a = i * pi / 3;
          canvas.drawCircle(top + Offset(cos(a) * r, sin(a) * r), r * .72, _fill(const Color(0xFFF2603C)));
        }
        canvas.drawCircle(top, r * .75, _fill(_sun));
      }
    } else {
      canvas.drawOval(Rect.fromCenter(center: base - Offset(0, h * .01), width: w * .16, height: h * .09), _fill(const Color(0xFF7A4A2B)));
    }
    canvas.drawPath(Path()..addPolygon([Offset(w * .26, h * .68), Offset(w * .74, h * .68), Offset(w * .66, h * .96), Offset(w * .34, h * .96)], true), _fill(const Color(0xFFE08A5B)));
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * .2, h * .62, w * .6, h * .11), Radius.circular(w * .03)), _fill(const Color(0xFFC96F42)));
  }

  @override
  bool shouldRepaint(PlantPainter o) => o.level != level;
}

/// Şablon paketlərinin kiçik şəkilləri.
class PackPainter extends CustomPainter {
  PackPainter(this.art);
  final PackArt art;

  static Color back(PackArt a) => switch (a) {
        PackArt.sunrise => const Color(0xFFFFCFBD),
        PackArt.desk => const Color(0xFFBFD0FF),
        PackArt.heart => const Color(0xFFFFC9D6),
        PackArt.home => const Color(0xFFBFE4F7),
        PackArt.book => const Color(0xFFFFE39A),
        PackArt.coin => const Color(0xFFBDEBCF),
        PackArt.phone => const Color(0xFFDCCBFA),
        PackArt.tent => const Color(0xFFBFE4F7),
      };

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height, u = s.shortestSide;
    final c = Offset(w / 2, h / 2);
    RRect rr(double cx, double cy, double rw, double rh, [double r = .04]) =>
        RRect.fromRectAndRadius(Rect.fromCenter(center: c + Offset(cx * u, cy * u), width: rw * u, height: rh * u), Radius.circular(r * u));
    canvas.drawRect(Offset.zero & s, _fill(back(art)));
    canvas.save();
    canvas.clipRect(Offset.zero & s);
    switch (art) {
      case PackArt.sunrise:
        paintSun(canvas, c + Offset(0, u * .12), u * .24, Mood.awake);
        canvas.drawRect(Rect.fromLTRB(0, c.dy + u * .2, w, h), _fill(const Color(0xFF3DB27A)));
      case PackArt.desk:
        canvas
          ..drawRRect(rr(0, -.06, .66, .44), _fill(_ink))
          ..drawRRect(rr(0, -.06, .57, .35, .02), _fill(Colors.white))
          ..drawRRect(rr(-.12, -.14, .24, .05, .02), _fill(const Color(0xFF2F5BEA)))
          ..drawRRect(rr(-.05, -.05, .38, .05, .02), _fill(const Color(0xFFBFD0FF)))
          ..drawRRect(rr(-.08, .04, .32, .05, .02), _fill(const Color(0xFFBFD0FF)))
          ..drawRRect(rr(0, .21, .84, .08, .03), _fill(const Color(0xFF55607F)))
          ..drawRect(Rect.fromLTRB(0, c.dy + u * .25, w, h), _fill(const Color(0xFFE08A5B)));
      case PackArt.heart:
        final k = u * .3;
        final o = c + Offset(0, u * .02);
        canvas.drawPath(
          Path()
            ..moveTo(o.dx, o.dy + k)
            ..cubicTo(o.dx - k * 1.9, o.dy - k * .1, o.dx - k * .9, o.dy - k * 1.35, o.dx, o.dy - k * .45)
            ..cubicTo(o.dx + k * .9, o.dy - k * 1.35, o.dx + k * 1.9, o.dy - k * .1, o.dx, o.dy + k),
          _fill(const Color(0xFFF2603C)),
        );
        canvas.drawPath(
          Path()..addPolygon([o + Offset(-k * .8, 0), o + Offset(-k * .3, 0), o + Offset(-k * .1, -k * .4), o + Offset(k * .15, k * .35), o + Offset(k * .32, 0), o + Offset(k * .8, 0)], false),
          _line(Colors.white, u * .045),
        );
      case PackArt.home:
        canvas.drawRect(Rect.fromLTRB(0, c.dy + u * .26, w, h), _fill(const Color(0xFF3DB27A)));
        _house(canvas, c + Offset(-u * .05, u * .3), u * .5);
        _tree(canvas, c + Offset(u * .42, u * .32), u * .42, const Color(0xFF17824F));
      case PackArt.book:
        for (final d in [-1.0, 1.0]) {
          canvas.drawPath(
            Path()
              ..moveTo(c.dx, c.dy - u * .16)
              ..quadraticBezierTo(c.dx + d * u * .2, c.dy - u * .28, c.dx + d * u * .4, c.dy - u * .2)
              ..lineTo(c.dx + d * u * .4, c.dy + u * .22)
              ..quadraticBezierTo(c.dx + d * u * .2, c.dy + u * .14, c.dx, c.dy + u * .26)
              ..close(),
            _fill(d < 0 ? Colors.white : const Color(0xFFF3F6FF)),
          );
          for (var i = 0; i < 3; i++) {
            canvas.drawLine(c + Offset(d * u * .09, u * (-.08 + i * .1)), c + Offset(d * u * .31, u * (-.12 + i * .1)), _line(const Color(0xFF2F5BEA), u * .025));
          }
        }
        canvas.drawLine(c + Offset(0, -u * .16), c + Offset(0, u * .26), _line(const Color(0xFFF2603C), u * .04));
      case PackArt.coin:
        for (final (x, y) in [(-.2, .22), (-.2, .12), (-.2, .02), (.2, .22)]) {
          canvas
            ..drawRRect(rr(x, y + .02, .34, .1, .05), _fill(const Color(0xFFE09B12)))
            ..drawRRect(rr(x, y, .34, .08, .04), _fill(_sun));
        }
        canvas
          ..drawCircle(c + Offset(u * .16, -u * .1), u * .2, _fill(const Color(0xFFE09B12)))
          ..drawCircle(c + Offset(u * .16, -u * .1), u * .15, _fill(_sun));
        final m = c + Offset(u * .16, -u * .1);
        canvas
          ..drawArc(Rect.fromCenter(center: m + Offset(0, u * .03), width: u * .16, height: u * .17), pi, pi, false, _line(_ink, u * .028))
          ..drawLine(m + Offset(0, -u * .09), m + Offset(0, u * .07), _line(_ink, u * .028));
      case PackArt.phone:
        canvas
          ..drawRRect(rr(0, 0, .4, .72, .07), _fill(_ink))
          ..drawRRect(rr(0, -.01, .32, .58, .03), _fill(const Color(0xFFBFE4F7)));
        paintSun(canvas, c + Offset(0, -u * .06), u * .09, Mood.happy);
        canvas
          ..drawRRect(rr(0, .18, .22, .05, .02), _fill(const Color(0xFF2F5BEA)))
          ..drawRRect(rr(.28, -.2, .26, .2, .06), _fill(const Color(0xFFF2603C)))
          ..drawCircle(c + Offset(u * .23, -u * .2), u * .025, _fill(Colors.white))
          ..drawCircle(c + Offset(u * .33, -u * .2), u * .025, _fill(Colors.white));
      case PackArt.tent:
        paintSun(canvas, c + Offset(u * .3, -u * .24), u * .11, Mood.happy);
        canvas
          ..drawRect(Rect.fromLTRB(0, c.dy + u * .26, w, h), _fill(const Color(0xFF3DB27A)))
          ..drawPath(Path()..addPolygon([c + Offset(-u * .46, u * .3), c + Offset(-u * .04, -u * .2), c + Offset(u * .38, u * .3)], true), _fill(const Color(0xFFF2603C)))
          ..drawPath(Path()..addPolygon([c + Offset(-u * .16, u * .3), c + Offset(-u * .04, -u * .2), c + Offset(u * .1, u * .3)], true), _fill(_ink));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PackPainter o) => o.art != art;
}

/// Faizin dəyişməsini yumşaq göstərir.
class AnimatedScene extends StatelessWidget {
  const AnimatedScene({super.key, required this.value, required this.builder, this.label});
  final double value;
  final CustomPainter Function(double) builder;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: label,
      image: true,
      child: ClipRect(
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: value),
          duration: still ? Duration.zero : const Duration(milliseconds: 900),
          curve: Curves.easeOutBack,
          builder: (_, v, _) => CustomPaint(painter: builder(value >= 1 && v > .97 ? 1 : min(v, .999)), size: Size.infinite),
        ),
      ),
    );
  }
}

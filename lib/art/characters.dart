import 'dart:math';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum Cast { poppy, buzzby, nibs }

enum Mood { idle, happy, sad }

/// The cast: Poppy the flower sprite, Buzzby the bee and Nibs the hedgehog.
/// Drawn in a unit square. [t] is time in seconds and drives idle movement.
abstract final class CharacterArt {
  static const _skin = Color(0xFFFFE0C2);

  static Paint _fill(Color c) => Paint()..color = c;
  static Paint _stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  static Paint _grad(Rect r, Color a, Color b) => Paint()
    ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [a, b]).createShader(r);

  static void draw(Canvas c, Cast who, Mood mood, double t) {
    c.save();
    // Squash and stretch from the feet.
    final bounce = mood == Mood.happy ? sin(t * 9).abs() : (sin(t * 2.4) + 1) / 2 * 0.25;
    final lift = mood == Mood.happy ? bounce * 0.06 : 0.0;
    final sy = 1 + (mood == Mood.sad ? -0.02 : bounce * 0.035);
    c.translate(0.5, 0.97 - lift);
    c.scale(2 - sy, sy);
    c.translate(-0.5, -0.97);
    switch (who) {
      case Cast.poppy:
        _poppy(c, mood, t);
      case Cast.buzzby:
        _buzzby(c, mood, t);
      case Cast.nibs:
        _nibs(c, mood, t);
    }
    c.restore();
  }

  static void _face(Canvas c, Offset o, double s, Mood mood, double t, {bool cheeks = true}) {
    final blink = mood == Mood.idle && t % 3.4 > 3.25;
    for (final side in [-1.0, 1.0]) {
      final e = o + Offset(side * 0.105 * s, 0);
      if (mood == Mood.happy) {
        c.drawArc(
          Rect.fromCenter(center: e, width: 0.085 * s, height: 0.09 * s),
          pi,
          pi,
          false,
          _stroke(Palette.ink, 0.024 * s),
        );
      } else if (blink) {
        c.drawLine(e - Offset(0.035 * s, 0), e + Offset(0.035 * s, 0), _stroke(Palette.ink, 0.02 * s));
      } else {
        c.drawOval(Rect.fromCenter(center: e, width: 0.085 * s, height: 0.115 * s), _fill(Palette.ink));
        c.drawCircle(e + Offset(-0.012 * s, -0.024 * s), 0.018 * s, _fill(Colors.white));
        c.drawCircle(e + Offset(0.014 * s, 0.024 * s), 0.009 * s, _fill(Colors.white));
      }
      if (mood == Mood.sad) {
        c.drawLine(
          e + Offset(side * 0.05 * s, -0.075 * s),
          e + Offset(-side * 0.035 * s, -0.105 * s),
          _stroke(Palette.ink, 0.018 * s),
        );
      }
      if (cheeks) {
        c.drawOval(
          Rect.fromCenter(center: e + Offset(side * 0.055 * s, 0.085 * s), width: 0.085 * s, height: 0.05 * s),
          _fill(const Color(0x80FF6B81)),
        );
      }
    }
    final m = o + Offset(0, 0.09 * s);
    if (mood == Mood.happy) {
      final mouth = Path()
        ..moveTo(m.dx - 0.06 * s, m.dy)
        ..quadraticBezierTo(m.dx, m.dy + 0.13 * s, m.dx + 0.06 * s, m.dy)
        ..close();
      c.drawPath(mouth, _fill(const Color(0xFF9C1F45)));
      c.save();
      c.clipPath(mouth);
      c.drawCircle(m + Offset(0, 0.075 * s), 0.035 * s, _fill(const Color(0xFFFF7D8F)));
      c.restore();
    } else if (mood == Mood.sad) {
      c.drawArc(
        Rect.fromCenter(center: m + Offset(0, 0.045 * s), width: 0.09 * s, height: 0.06 * s),
        pi,
        pi,
        false,
        _stroke(Palette.ink, 0.018 * s),
      );
    } else {
      c.drawArc(
        Rect.fromCenter(center: m, width: 0.09 * s, height: 0.06 * s),
        0.15,
        pi - 0.3,
        false,
        _stroke(Palette.ink, 0.018 * s),
      );
    }
  }

  static void _poppy(Canvas c, Mood mood, double t) {
    final sway = sin(t * 2) * 0.012;
    // Legs and boots.
    for (final x in [0.43, 0.57]) {
      c.drawLine(Offset(x, 0.8), Offset(x, 0.92), _stroke(_skin, 0.045));
      final boot = RRect.fromRectAndRadius(
        Rect.fromLTRB(x - 0.055, 0.89, x + 0.055, 0.97),
        const Radius.circular(0.035),
      );
      c.drawRRect(boot, _fill(const Color(0xFF9A4E22)));
      c.drawRRect(boot, _stroke(Palette.ink, 0.012));
    }
    // Arms: up when cheering.
    final up = mood == Mood.happy ? 0.17 + sin(t * 9) * 0.02 : (mood == Mood.sad ? -0.09 : -0.04 + sway);
    for (final side in [-1.0, 1.0]) {
      final hand = Offset(0.5 + side * 0.23, 0.68 - up);
      final p = Path()
        ..moveTo(0.5 + side * 0.09, 0.64)
        ..quadraticBezierTo(0.5 + side * 0.2, 0.7 - up * 0.3, hand.dx, hand.dy);
      c.drawPath(p, _stroke(Palette.ink, 0.062));
      c.drawPath(p, _stroke(_skin, 0.042));
      c.drawCircle(hand, 0.034, _fill(Palette.ink));
      c.drawCircle(hand, 0.026, _fill(_skin));
    }
    // Leaf dress.
    final dress = Path()
      ..moveTo(0.42, 0.57)
      ..lineTo(0.58, 0.57)
      ..quadraticBezierTo(0.7, 0.72, 0.71, 0.8)
      ..quadraticBezierTo(0.66, 0.87, 0.61, 0.8)
      ..quadraticBezierTo(0.55, 0.88, 0.5, 0.81)
      ..quadraticBezierTo(0.45, 0.88, 0.39, 0.8)
      ..quadraticBezierTo(0.34, 0.87, 0.29, 0.8)
      ..quadraticBezierTo(0.3, 0.72, 0.42, 0.57)
      ..close();
    c.drawPath(
      dress,
      _grad(const Rect.fromLTRB(0.3, 0.57, 0.7, 0.86), const Color(0xFF86E56B), const Color(0xFF2EA14B)),
    );
    c.drawPath(dress, _stroke(Palette.ink, 0.016));
    c.drawLine(const Offset(0.5, 0.62), const Offset(0.5, 0.78), _stroke(const Color(0x66FFFFFF), 0.012));
    // Petal mane.
    const h = Offset(0.5, 0.36);
    for (final (n, r, size, a, b) in [
      (7, 0.2, 0.135, const Color(0xFFE02546), const Color(0xFFB3123C)),
      (7, 0.155, 0.125, const Color(0xFFFF7078), const Color(0xFFF2354F)),
    ]) {
      for (var i = 0; i < n; i++) {
        final ang = -pi / 2 + i * 2 * pi / n + (r > 0.18 ? pi / n : 0) + sway * 2;
        final o = h + Offset(cos(ang), sin(ang)) * r;
        final rect = Rect.fromCircle(center: o, radius: size);
        c.drawCircle(o, size, _grad(rect, a, b));
        c.drawCircle(o, size, _stroke(Palette.ink, 0.012));
      }
    }
    // Face and seed-crown fringe.
    c.drawCircle(h, 0.19, _fill(_skin));
    c.save();
    c.clipPath(Path()..addOval(Rect.fromCircle(center: h, radius: 0.19)));
    final fringe = Path()
      ..moveTo(0.28, 0.1)
      ..lineTo(0.72, 0.1)
      ..lineTo(0.72, 0.31)
      ..quadraticBezierTo(0.64, 0.33, 0.6, 0.25)
      ..quadraticBezierTo(0.55, 0.32, 0.48, 0.25)
      ..quadraticBezierTo(0.42, 0.34, 0.28, 0.33)
      ..close();
    c.drawPath(fringe, _fill(const Color(0xFF4A2350)));
    c.restore();
    c.drawCircle(h, 0.19, _stroke(Palette.ink, 0.015));
    for (var i = 0; i < 3; i++) {
      final x = 0.44 + i * 0.06;
      c.drawLine(Offset(x, 0.18), Offset(x + (i - 1) * 0.025 + sway, 0.115), _stroke(Palette.ink, 0.012));
      c.drawCircle(Offset(x + (i - 1) * 0.025 + sway, 0.11), 0.017, _fill(Palette.gold));
    }
    _face(c, const Offset(0.5, 0.385), 0.95, mood, t);
  }

  static void _buzzby(Canvas c, Mood mood, double t) {
    final hover = mood == Mood.sad ? 0.1 : sin(t * 3) * 0.025;
    c.save();
    c.translate(0, hover);
    final flap = 0.75 + 0.25 * sin(t * 34);
    for (final side in [-1.0, 1.0]) {
      c.save();
      c.translate(0.5 + side * 0.1, 0.36);
      c.rotate(side * 0.6);
      c.scale(flap, 1);
      const w = Rect.fromLTRB(-0.11, -0.32, 0.11, 0.02);
      c.drawOval(w, _grad(w, const Color(0xE6FFFFFF), const Color(0x99A6E3FF)));
      c.drawOval(w, _stroke(Palette.ink, 0.013));
      c.restore();
    }
    const body = Rect.fromLTRB(0.17, 0.3, 0.83, 0.86);
    final p = Path()..addOval(body);
    c.drawPath(
      Path()
        ..moveTo(0.44, 0.84)
        ..lineTo(0.56, 0.84)
        ..lineTo(0.5, 0.94)
        ..close(),
      _fill(Palette.ink),
    );
    c.drawPath(p, _grad(body, const Color(0xFFFFE66B), const Color(0xFFFFAA18)));
    c.save();
    c.clipPath(p);
    for (final y in [0.665, 0.785]) {
      c.drawRect(Rect.fromLTRB(0.1, y, 0.9, y + 0.065), _fill(const Color(0xFF4A2350)));
    }
    c.restore();
    c.drawPath(p, _stroke(Palette.ink, 0.017));
    c.drawOval(const Rect.fromLTRB(0.28, 0.345, 0.46, 0.41), _fill(const Color(0x99FFFFFF)));
    for (final side in [-1.0, 1.0]) {
      final tip = Offset(0.5 + side * 0.17, 0.17 + sin(t * 4 + side) * 0.01);
      c.drawPath(
        Path()
          ..moveTo(0.5 + side * 0.08, 0.33)
          ..quadraticBezierTo(0.5 + side * 0.09, 0.2, tip.dx, tip.dy),
        _stroke(Palette.ink, 0.018),
      );
      c.drawCircle(tip, 0.03, _fill(Palette.poppy));
      c.drawCircle(tip, 0.03, _stroke(Palette.ink, 0.012));
    }
    _face(c, const Offset(0.5, 0.5), 1.15, mood, t);
    c.restore();
  }

  static void _nibs(Canvas c, Mood mood, double t) {
    for (final x in [0.38, 0.62]) {
      final foot = Rect.fromCenter(center: Offset(x, 0.94), width: 0.15, height: 0.075);
      c.drawOval(foot, _fill(const Color(0xFFD99A6A)));
      c.drawOval(foot, _stroke(Palette.ink, 0.013));
    }
    // Spiky back.
    final spikes = Path();
    for (var i = 0; i <= 26; i++) {
      final a = pi * 0.86 + i * (pi * 1.28) / 26;
      final r = i.isEven ? 0.33 : 0.42 + sin(t * 3 + i) * 0.006;
      final o = Offset(0.5 + cos(a) * r, 0.62 + sin(a) * r * 1.05);
      i == 0 ? spikes.moveTo(o.dx, o.dy) : spikes.lineTo(o.dx, o.dy);
    }
    spikes.close();
    c.drawPath(
      spikes,
      _grad(const Rect.fromLTRB(0.1, 0.18, 0.9, 0.9), const Color(0xFF8C62C9), const Color(0xFF4E2E8C)),
    );
    c.drawPath(spikes, _stroke(Palette.ink, 0.017));
    for (final side in [-1.0, 1.0]) {
      final ear = Offset(0.5 + side * 0.23, 0.43);
      c.drawCircle(ear, 0.07, _fill(const Color(0xFFE9B384)));
      c.drawCircle(ear, 0.07, _stroke(Palette.ink, 0.014));
      c.drawCircle(ear, 0.035, _fill(const Color(0xFFFF9FA8)));
    }
    const body = Rect.fromLTRB(0.22, 0.4, 0.78, 0.94);
    c.drawOval(body, _grad(body, const Color(0xFFFFE7CB), const Color(0xFFF3C295)));
    c.drawOval(body, _stroke(Palette.ink, 0.016));
    final up = mood == Mood.happy ? 0.12 : 0.0;
    for (final side in [-1.0, 1.0]) {
      final hand = Offset(0.5 + side * (mood == Mood.happy ? 0.3 : 0.17), 0.78 - up);
      c.drawCircle(hand, 0.045, _fill(const Color(0xFFE9B384)));
      c.drawCircle(hand, 0.045, _stroke(Palette.ink, 0.013));
    }
    _face(c, const Offset(0.5, 0.57), 1.05, mood, t);
    c.drawOval(Rect.fromCenter(center: const Offset(0.5, 0.625), width: 0.06, height: 0.042), _fill(Palette.ink));
  }
}

/// A living character. Stands still when the system asks for less motion.
class CharacterView extends StatefulWidget {
  const CharacterView(this.who, {super.key, this.mood = Mood.idle, this.size = 120, this.phase = 0});
  final Cast who;
  final Mood mood;
  final double size;
  final double phase;

  @override
  State<CharacterView> createState() => _CharacterViewState();
}

class _CharacterViewState extends State<CharacterView> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 60));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(size: Size.square(widget.size), painter: _CharacterPainter(_c, widget)),
    ),
  );
}

class _CharacterPainter extends CustomPainter {
  _CharacterPainter(this.c, this.w) : super(repaint: c);
  final AnimationController c;
  final CharacterView w;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width);
    CharacterArt.draw(canvas, w.who, w.mood, c.value * 60 + w.phase);
  }

  @override
  bool shouldRepaint(_CharacterPainter old) => old.w.mood != w.mood || old.w.who != w.who;
}

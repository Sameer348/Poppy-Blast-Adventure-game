import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/level.dart';
import '../models/piece.dart';
import '../theme/app_theme.dart';

/// Original vector art for everything on the board. All of it is drawn in a
/// unit square (0-1) and scaled by the caller.
abstract final class PieceArt {
  static Paint _fill(Color c) => Paint()..color = c;

  static Paint _grad(
    Rect r,
    List<Color> colors, {
    Alignment from = Alignment.topCenter,
    Alignment to = Alignment.bottomCenter,
  }) => Paint()..shader = LinearGradient(begin: from, end: to, colors: colors).createShader(r);

  static Paint _stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  /// A chunky toy block: dark base, bright face, gloss on top.
  static void _block(Canvas c, Color color, {double radius = 0.24}) {
    final base = RRect.fromRectAndRadius(const Rect.fromLTRB(0.04, 0.07, 0.96, 0.98), Radius.circular(radius));
    c.drawRRect(base, _fill(darken(color, 0.42)));
    const face = Rect.fromLTRB(0.04, 0.03, 0.96, 0.88);
    final faceR = RRect.fromRectAndRadius(face, Radius.circular(radius));
    c.drawRRect(faceR, _grad(face, [lighten(color, 0.28), color, darken(color, 0.1)]));
    c.save();
    c.clipRRect(faceR);
    c.drawOval(
      const Rect.fromLTRB(-0.12, -0.32, 1.12, 0.36),
      _grad(const Rect.fromLTRB(0, 0, 1, 0.36), [const Color(0x80FFFFFF), const Color(0x1AFFFFFF)]),
    );
    c.restore();
    c.drawRRect(faceR.deflate(0.02), _stroke(const Color(0x59FFFFFF), 0.025));
    c.drawOval(const Rect.fromLTRB(0.14, 0.09, 0.3, 0.16), _fill(const Color(0xCCFFFFFF)));
  }

  /// Each colour also has its own emblem, so colour is never the only cue.
  static Path emblem(int color) {
    final p = Path();
    switch (color) {
      case 0: // poppy
        for (var i = 0; i < 4; i++) {
          final a = pi / 4 + i * pi / 2;
          p.addOval(Rect.fromCircle(center: Offset(0.5 + cos(a) * 0.12, 0.46 + sin(a) * 0.12), radius: 0.145));
        }
      case 1: // dew drop
        p
          ..moveTo(0.5, 0.17)
          ..cubicTo(0.56, 0.32, 0.72, 0.42, 0.72, 0.55)
          ..cubicTo(0.72, 0.82, 0.28, 0.82, 0.28, 0.55)
          ..cubicTo(0.28, 0.42, 0.44, 0.32, 0.5, 0.17)
          ..close();
      case 2: // leaf
        p
          ..moveTo(0.26, 0.7)
          ..cubicTo(0.18, 0.38, 0.42, 0.2, 0.76, 0.2)
          ..cubicTo(0.78, 0.54, 0.6, 0.78, 0.26, 0.7)
          ..close();
      case 3: // sun star
        for (var i = 0; i < 10; i++) {
          final a = -pi / 2 + i * pi / 5;
          final r = i.isEven ? 0.3 : 0.155;
          final o = Offset(0.5 + cos(a) * r, 0.48 + sin(a) * r);
          i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
        }
        p.close();
      case 4: // heart berry
        p
          ..moveTo(0.5, 0.72)
          ..cubicTo(0.1, 0.46, 0.24, 0.16, 0.5, 0.33)
          ..cubicTo(0.76, 0.16, 0.9, 0.46, 0.5, 0.72)
          ..close();
      default: // amber moon
        p.addPath(
          Path.combine(
            PathOperation.difference,
            Path()..addOval(Rect.fromCircle(center: const Offset(0.47, 0.46), radius: 0.27)),
            Path()..addOval(Rect.fromCircle(center: const Offset(0.6, 0.38), radius: 0.21)),
          ),
          Offset.zero,
        );
    }
    return p;
  }

  static void _emblem(Canvas c, int color) {
    final base = Palette.cubes[color];
    final p = emblem(color);
    c.drawPath(p.shift(const Offset(0, 0.03)), _fill(darken(base, 0.35)));
    if (color == 3) c.drawPath(p, _stroke(Colors.white, 0.05));
    c.drawPath(p, _grad(const Rect.fromLTRB(0.2, 0.18, 0.8, 0.75), [Colors.white, lighten(base, 0.72)]));
    switch (color) {
      case 0:
        c.drawCircle(const Offset(0.5, 0.46), 0.085, _fill(darken(base, 0.5)));
        c.drawCircle(const Offset(0.48, 0.44), 0.03, _fill(Palette.gold));
      case 2:
        c.drawLine(const Offset(0.32, 0.66), const Offset(0.64, 0.33), _stroke(darken(base, 0.1), 0.035));
      case 1:
        c.drawArc(const Rect.fromLTRB(0.36, 0.42, 0.6, 0.68), pi * 0.6, pi * 0.5, false, _stroke(base, 0.04));
    }
  }

  static void cube(Canvas c, int color) {
    _block(c, Palette.cubes[color]);
    _emblem(c, color);
  }

  static void rocket(Canvas c, int color, {required bool vertical}) {
    c.save();
    if (vertical) {
      c.translate(0.5, 0.5);
      c.rotate(-pi / 2);
      c.translate(-0.5, -0.5);
    }
    // Double-ended: a nose at each side, because it fires both ways.
    final fin = Path()
      ..moveTo(0.36, 0.3)
      ..lineTo(0.5, 0.12)
      ..lineTo(0.64, 0.3)
      ..close()
      ..moveTo(0.36, 0.7)
      ..lineTo(0.5, 0.88)
      ..lineTo(0.64, 0.7)
      ..close();
    c.drawPath(fin, _fill(Palette.gold));
    c.drawPath(fin, _stroke(Palette.ink, 0.03));
    final body = Path()
      ..moveTo(0.02, 0.5)
      ..quadraticBezierTo(0.14, 0.24, 0.32, 0.25)
      ..lineTo(0.68, 0.25)
      ..quadraticBezierTo(0.86, 0.24, 0.98, 0.5)
      ..quadraticBezierTo(0.86, 0.76, 0.68, 0.75)
      ..lineTo(0.32, 0.75)
      ..quadraticBezierTo(0.14, 0.76, 0.02, 0.5)
      ..close();
    const r = Rect.fromLTRB(0, 0.25, 1, 0.75);
    c.drawPath(body, _grad(r, [Colors.white, const Color(0xFFDCE6FF), const Color(0xFFA9B6E8)]));
    c.save();
    c.clipPath(body);
    final red = _grad(r, [const Color(0xFFFF8A8F), Palette.poppy, const Color(0xFFC4224A)]);
    c.drawRect(const Rect.fromLTRB(0, 0.2, 0.24, 0.8), red);
    c.drawRect(const Rect.fromLTRB(0.76, 0.2, 1, 0.8), red);
    c.restore();
    c.drawPath(body, _stroke(Palette.ink, 0.035));
    c.drawCircle(const Offset(0.5, 0.5), 0.13, _fill(Palette.ink));
    c.drawCircle(
      const Offset(0.5, 0.5),
      0.095,
      _grad(const Rect.fromLTRB(0.4, 0.4, 0.6, 0.6), [const Color(0xFF9BE8FF), Palette.sky]),
    );
    c.drawCircle(const Offset(0.47, 0.46), 0.03, _fill(Colors.white));
    c.restore();
  }

  static void bomb(Canvas c) {
    c.drawArc(const Rect.fromLTRB(0.5, 0.06, 0.86, 0.4), pi, pi * 0.75, false, _stroke(const Color(0xFFB98A5A), 0.06));
    for (var i = 0; i < 8; i++) {
      final a = i * pi / 4;
      c.drawLine(
        Offset(0.82 + cos(a) * 0.04, 0.14 + sin(a) * 0.04),
        Offset(0.82 + cos(a) * 0.12, 0.14 + sin(a) * 0.12),
        _stroke(i.isEven ? Palette.gold : Palette.poppy, 0.04),
      );
    }
    const o = Offset(0.48, 0.57);
    const r = Rect.fromLTRB(0.1, 0.19, 0.86, 0.95);
    c.drawCircle(
      o,
      0.38,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.4, -0.5),
          radius: 1.1,
          colors: [Color(0xFF9A78E8), Color(0xFF5030A0), Color(0xFF2A1260)],
        ).createShader(r),
    );
    c.drawCircle(o, 0.38, _stroke(Palette.ink, 0.035));
    // A poppy seal instead of the usual skull.
    c.save();
    c.translate(0.14, 0.25);
    c.scale(0.68);
    c.drawPath(emblem(0), _fill(Palette.poppy));
    c.drawCircle(const Offset(0.5, 0.46), 0.08, _fill(Palette.ink));
    c.restore();
    c.drawOval(const Rect.fromLTRB(0.22, 0.28, 0.4, 0.38), _fill(const Color(0xB3FFFFFF)));
  }

  static void rainbow(Canvas c) {
    const o = Offset(0.5, 0.5);
    const r = Rect.fromLTRB(0.07, 0.07, 0.93, 0.93);
    c.save();
    c.clipPath(Path()..addOval(r));
    for (var i = 0; i < 6; i++) {
      // Curved petals, like a beach ball mid-spin.
      final a = i * pi / 3;
      final p = Path()
        ..moveTo(0.5, 0.5)
        ..quadraticBezierTo(0.5 + cos(a + 0.6) * 0.3, 0.5 + sin(a + 0.6) * 0.3, 0.5 + cos(a) * 0.6, 0.5 + sin(a) * 0.6)
        ..lineTo(0.5 + cos(a + pi / 6) * 0.8, 0.5 + sin(a + pi / 6) * 0.8)
        ..lineTo(0.5 + cos(a + pi / 3) * 0.6, 0.5 + sin(a + pi / 3) * 0.6)
        ..quadraticBezierTo(0.5 + cos(a + pi / 3 + 0.6) * 0.3, 0.5 + sin(a + pi / 3 + 0.6) * 0.3, 0.5, 0.5)
        ..close();
      c.drawPath(p, _fill(Palette.cubes[const [0, 5, 3, 2, 1, 4][i]]));
    }
    c.drawCircle(
      o,
      0.44,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.45),
          radius: 1.05,
          colors: [Color(0x99FFFFFF), Color(0x00FFFFFF), Color(0x662A1260)],
          stops: [0, 0.45, 1],
        ).createShader(r),
    );
    c.restore();
    c.drawCircle(o, 0.43, _stroke(Palette.ink, 0.035));
    c.save();
    c.translate(0.31, 0.32);
    c.scale(0.38);
    c.drawPath(emblem(3), _stroke(Palette.ink, 0.12));
    c.drawPath(emblem(3), _fill(Colors.white));
    c.restore();
    c.drawOval(const Rect.fromLTRB(0.22, 0.15, 0.42, 0.26), _fill(const Color(0xCCFFFFFF)));
  }

  static void wood(Canvas c, int hp) {
    const box = Rect.fromLTRB(0.03, 0.04, 0.97, 0.97);
    final rr = RRect.fromRectAndRadius(box, const Radius.circular(0.12));
    c.drawRRect(rr, _fill(const Color(0xFF6B3A18)));
    c.save();
    c.clipRRect(rr.deflate(0.02));
    for (var i = 0; i < 3; i++) {
      final plank = Rect.fromLTRB(0.03, 0.06 + i * 0.295, 0.97, 0.33 + i * 0.295);
      c.drawRect(plank, _grad(plank, [const Color(0xFFF0B26B), const Color(0xFFCF8440)]));
      final y = plank.center.dy;
      c.drawLine(Offset(0.2, y - 0.03), Offset(0.46, y - 0.05), _stroke(const Color(0x66814519), 0.02));
      c.drawLine(Offset(0.55, y + 0.05), Offset(0.8, y + 0.04), _stroke(const Color(0x66814519), 0.02));
    }
    c.restore();
    c.drawRRect(rr.deflate(0.04), _stroke(const Color(0xFFA9622B), 0.08));
    c.drawRRect(rr.deflate(0.01), _stroke(const Color(0xFF6B3A18), 0.03));
    if (hp > 1) {
      // Iron straps mark the crate that needs two hits.
      for (final flip in [false, true]) {
        final a = Offset(flip ? 0.88 : 0.12, 0.13), b = Offset(flip ? 0.12 : 0.88, 0.88);
        c.drawLine(a, b, _stroke(const Color(0xFF45506B), 0.15));
        c.drawLine(a, b, _stroke(const Color(0xFF9FB0D0), 0.09));
      }
      c.drawCircle(const Offset(0.5, 0.505), 0.12, _fill(const Color(0xFF45506B)));
      c.drawCircle(const Offset(0.5, 0.495), 0.08, _fill(Palette.gold));
    } else {
      for (final o in const [Offset(0.13, 0.14), Offset(0.87, 0.14), Offset(0.13, 0.87), Offset(0.87, 0.87)]) {
        c.drawCircle(o, 0.032, _fill(const Color(0xFFFFE0A8)));
      }
    }
  }

  static void stone(Canvas c) {
    final p = Path()
      ..moveTo(0.2, 0.08)
      ..lineTo(0.72, 0.05)
      ..lineTo(0.95, 0.28)
      ..lineTo(0.96, 0.76)
      ..lineTo(0.76, 0.96)
      ..lineTo(0.22, 0.96)
      ..lineTo(0.04, 0.74)
      ..lineTo(0.05, 0.3)
      ..close();
    const r = Rect.fromLTRB(0, 0, 1, 1);
    c.drawPath(
      p,
      _grad(r, [const Color(0xFFB9C2D6), const Color(0xFF7C86A3)], from: Alignment.topLeft, to: Alignment.bottomRight),
    );
    c.drawPath(
      Path()
        ..moveTo(0.2, 0.08)
        ..lineTo(0.72, 0.05)
        ..lineTo(0.62, 0.3)
        ..lineTo(0.28, 0.34)
        ..lineTo(0.05, 0.3)
        ..close(),
      _fill(const Color(0xFFDCE2F0)),
    );
    c.drawPath(
      Path()
        ..moveTo(0.62, 0.3)
        ..lineTo(0.95, 0.28)
        ..lineTo(0.96, 0.76)
        ..lineTo(0.76, 0.96)
        ..lineTo(0.68, 0.66)
        ..close(),
      _fill(const Color(0xFF66708F)),
    );
    c.drawPath(p, _stroke(const Color(0xFF3C4460), 0.04));
    final moss = _fill(const Color(0xFF6CCB6A));
    c.drawOval(const Rect.fromLTRB(0.08, 0.76, 0.36, 0.92), moss);
    c.drawOval(const Rect.fromLTRB(0.26, 0.83, 0.48, 0.95), moss);
    c.drawPath(
      Path()
        ..moveTo(0.4, 0.42)
        ..lineTo(0.5, 0.54)
        ..lineTo(0.42, 0.66),
      _stroke(const Color(0xFF4B5474), 0.03),
    );
  }

  static void acorn(Canvas c) {
    const body = Rect.fromLTRB(0.18, 0.28, 0.82, 0.96);
    final nut = Path()
      ..moveTo(0.18, 0.42)
      ..cubicTo(0.18, 0.78, 0.38, 0.84, 0.5, 0.96)
      ..cubicTo(0.62, 0.84, 0.82, 0.78, 0.82, 0.42)
      ..close();
    c.drawPath(
      nut,
      _grad(
        body,
        [const Color(0xFFFFE27A), const Color(0xFFF2A21D)],
        from: Alignment.topLeft,
        to: Alignment.bottomRight,
      ),
    );
    c.drawPath(nut, _stroke(Palette.ink, 0.04));
    final cap = Path()
      ..moveTo(0.1, 0.46)
      ..cubicTo(0.08, 0.1, 0.92, 0.1, 0.9, 0.46)
      ..quadraticBezierTo(0.5, 0.56, 0.1, 0.46)
      ..close();
    c.drawLine(const Offset(0.5, 0.2), const Offset(0.58, 0.06), _stroke(Palette.ink, 0.1));
    c.drawLine(const Offset(0.5, 0.2), const Offset(0.58, 0.06), _stroke(const Color(0xFF9A5A2C), 0.05));
    c.drawPath(cap, _grad(body, [const Color(0xFFC47A3D), const Color(0xFF7E4320)]));
    c.drawPath(cap, _stroke(Palette.ink, 0.04));
    // Friendly face: this is a passenger, not an obstacle.
    for (final x in [0.39, 0.61]) {
      c.drawCircle(Offset(x, 0.61), 0.05, _fill(Palette.ink));
      c.drawCircle(Offset(x - 0.015, 0.595), 0.018, _fill(Colors.white));
    }
    c.drawArc(const Rect.fromLTRB(0.43, 0.62, 0.57, 0.74), 0.2, pi - 0.4, false, _stroke(Palette.ink, 0.03));
    c.drawOval(const Rect.fromLTRB(0.26, 0.22, 0.46, 0.3), _fill(const Color(0x66FFFFFF)));
  }

  static void _iceOver(Canvas c, int layers) {
    const r = Rect.fromLTRB(0.01, 0.01, 0.99, 0.99);
    final rr = RRect.fromRectAndRadius(r, const Radius.circular(0.16));
    final a = layers > 1 ? 0xD9 : 0x99;
    c.drawRRect(
      rr,
      _grad(
        r,
        [const Color(0xFFE9FBFF).withAlpha(a), const Color(0xFF8FDCFF).withAlpha(a - 0x30)],
        from: Alignment.topLeft,
        to: Alignment.bottomRight,
      ),
    );
    c.drawRRect(rr.deflate(0.025), _stroke(Colors.white, 0.05));
    c.drawLine(const Offset(0.16, 0.34), const Offset(0.36, 0.14), _stroke(Colors.white, 0.06));
    c.drawLine(const Offset(0.18, 0.52), const Offset(0.5, 0.18), _stroke(const Color(0xB3FFFFFF), 0.035));
    if (layers > 1) {
      final s = _stroke(const Color(0xFF3E9FE0), 0.05);
      for (var i = 0; i < 3; i++) {
        final d = Offset(cos(i * pi / 3), sin(i * pi / 3)) * 0.24;
        c.drawLine(const Offset(0.5, 0.5) - d, const Offset(0.5, 0.5) + d, s);
      }
    }
  }

  static void _lockOver(Canvas c) {
    for (final flip in [false, true]) {
      for (var i = 0; i < 8; i++) {
        final t = 0.1 + i * 0.114;
        final o = Offset(flip ? 1 - t : t, t);
        c.drawCircle(o, 0.07, _stroke(const Color(0xFF3C4460), 0.06));
        c.drawCircle(o, 0.07, _stroke(const Color(0xFFC9D4EA), 0.028));
      }
    }
    c.drawArc(const Rect.fromLTRB(0.36, 0.26, 0.64, 0.6), pi, pi, false, _stroke(const Color(0xFF3C4460), 0.1));
    c.drawArc(const Rect.fromLTRB(0.36, 0.26, 0.64, 0.6), pi, pi, false, _stroke(const Color(0xFFDDE5F5), 0.05));
    const b = Rect.fromLTRB(0.28, 0.43, 0.72, 0.77);
    final rr = RRect.fromRectAndRadius(b, const Radius.circular(0.08));
    c.drawRRect(rr, _grad(b, [const Color(0xFFFFDE6B), const Color(0xFFF09A1A)]));
    c.drawRRect(rr, _stroke(const Color(0xFF6B3A18), 0.035));
    c.drawCircle(const Offset(0.5, 0.57), 0.045, _fill(const Color(0xFF6B3A18)));
    c.drawLine(const Offset(0.5, 0.57), const Offset(0.5, 0.67), _stroke(const Color(0xFF6B3A18), 0.04));
  }

  static void hammer(Canvas c) {
    c.save();
    c.translate(0.5, 0.5);
    c.rotate(pi / 5);
    c.translate(-0.5, -0.5);
    final handle = RRect.fromRectAndRadius(const Rect.fromLTRB(0.43, 0.36, 0.57, 1.02), const Radius.circular(0.07));
    c.drawRRect(handle, _grad(handle.outerRect, [const Color(0xFFF0B26B), const Color(0xFFB3692C)]));
    c.drawRRect(handle, _stroke(Palette.ink, 0.035));
    const h = Rect.fromLTRB(0.14, 0.06, 0.86, 0.42);
    final head = RRect.fromRectAndRadius(h, const Radius.circular(0.12));
    c.drawRRect(head, _grad(h, [const Color(0xFFFF9AA0), Palette.poppy, const Color(0xFFB81E46)]));
    for (final x in [0.14, 0.7]) {
      c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(x, 0.06, x + 0.16, 0.42), const Radius.circular(0.08)),
        _fill(Palette.gold),
      );
    }
    c.drawRRect(head, _stroke(Palette.ink, 0.035));
    c.drawLine(const Offset(0.36, 0.14), const Offset(0.6, 0.14), _stroke(const Color(0x99FFFFFF), 0.04));
    c.restore();
  }

  static void piece(Canvas c, PieceType type, {int color = 0, int hp = 1, int ice = 0, bool locked = false}) {
    switch (type) {
      case PieceType.cube:
        cube(c, color);
        if (ice > 0) _iceOver(c, ice);
        if (locked) _lockOver(c);
      case PieceType.rocketH:
        rocket(c, color, vertical: false);
      case PieceType.rocketV:
        rocket(c, color, vertical: true);
      case PieceType.bomb:
        bomb(c);
      case PieceType.rainbow:
        rainbow(c);
      case PieceType.wood:
        wood(c, hp);
      case PieceType.stone:
        stone(c);
      case PieceType.acorn:
        acorn(c);
    }
  }

  static void star(Canvas c, {bool lit = true}) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final a = -pi / 2 + i * pi / 5;
      final r = i.isEven ? 0.44 : 0.23;
      final o = Offset(0.5 + cos(a) * r, 0.53 + sin(a) * r);
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    p.close();
    const r = Rect.fromLTRB(0, 0, 1, 1);
    c.drawPath(p, _stroke(lit ? const Color(0xFF9A4A00) : const Color(0xFF584277), 0.14));
    c.drawPath(p, _stroke(lit ? const Color(0xFFFFB400) : const Color(0xFF7D689C), 0.07));
    c.drawPath(
      p,
      _grad(
        r,
        lit ? [const Color(0xFFFFF3A6), const Color(0xFFFFC21A)] : [const Color(0xFF8E7BAB), const Color(0xFF705B90)],
      ),
    );
    if (lit) c.drawOval(const Rect.fromLTRB(0.34, 0.27, 0.48, 0.35), _fill(const Color(0xCCFFFFFF)));
  }

  static void coin(Canvas c) {
    const r = Rect.fromLTRB(0.05, 0.05, 0.95, 0.95);
    c.drawCircle(const Offset(0.5, 0.53), 0.44, _fill(const Color(0xFF9A4A00)));
    c.drawCircle(const Offset(0.5, 0.48), 0.43, _grad(r, [const Color(0xFFFFE978), const Color(0xFFFFAE12)]));
    c.drawCircle(const Offset(0.5, 0.48), 0.32, _stroke(const Color(0xFFD9820A), 0.05));
    c.save();
    c.translate(0.18, 0.18);
    c.scale(0.64);
    c.drawPath(emblem(0), _fill(const Color(0xFFD9820A)));
    c.drawCircle(const Offset(0.5, 0.46), 0.08, _fill(const Color(0xFFFFE978)));
    c.restore();
    c.drawArc(const Rect.fromLTRB(0.13, 0.11, 0.87, 0.85), pi * 1.1, pi * 0.3, false, _stroke(Colors.white, 0.05));
  }

  static void chest(Canvas c, {bool open = false}) {
    const wood = [Color(0xFFD9853F), Color(0xFF9A4E22)];
    if (open) {
      c.drawCircle(
        const Offset(0.5, 0.42),
        0.42,
        Paint()
          ..shader = const RadialGradient(colors: [Color(0xFFFFF6B0), Color(0x00FFE36B)])
              .createShader(const Rect.fromLTRB(0.08, 0, 0.92, 0.84)),
      );
    }
    final lid = open ? const Rect.fromLTRB(0.1, 0.04, 0.9, 0.3) : const Rect.fromLTRB(0.06, 0.16, 0.94, 0.54);
    final lidR = RRect.fromRectAndCorners(
      lid,
      topLeft: const Radius.circular(0.2),
      topRight: const Radius.circular(0.2),
    );
    c.drawRRect(lidR, _grad(lid, [const Color(0xFFF0A65C), wood[1]]));
    c.drawRRect(lidR, _stroke(Palette.ink, 0.04));
    if (open) {
      for (final (x, y) in [(0.28, 0.44), (0.5, 0.38), (0.72, 0.44)]) {
        c.save();
        c.translate(x - 0.13, y - 0.13);
        c.scale(0.26);
        coin(c);
        c.restore();
      }
    }
    const box = Rect.fromLTRB(0.06, 0.48, 0.94, 0.94);
    final boxR = RRect.fromRectAndRadius(box, const Radius.circular(0.08));
    c.drawRRect(boxR, _grad(box, wood));
    for (final x in [0.16, 0.72]) {
      c.drawRect(Rect.fromLTRB(x, 0.48, x + 0.12, 0.94), _fill(Palette.gold));
      if (!open) c.drawRect(Rect.fromLTRB(x, 0.19, x + 0.12, 0.48), _fill(Palette.gold));
    }
    c.drawRRect(boxR, _stroke(Palette.ink, 0.04));
    final clasp = RRect.fromRectAndRadius(const Rect.fromLTRB(0.4, 0.42, 0.6, 0.66), const Radius.circular(0.06));
    c.drawRRect(clasp, _grad(clasp.outerRect, [const Color(0xFFFFF0A0), Palette.gold]));
    c.drawRRect(clasp, _stroke(Palette.ink, 0.035));
    c.drawCircle(const Offset(0.5, 0.53), 0.03, _fill(Palette.ink));
  }

  static void goal(Canvas c, GoalType g) {
    switch (g) {
      case GoalType.wood:
        wood(c, 1);
      case GoalType.ice:
        cube(c, 1);
        _iceOver(c, 1);
      case GoalType.lock:
        cube(c, 5);
        _lockOver(c);
      case GoalType.stone:
        stone(c);
      case GoalType.acorn:
        acorn(c);
      case GoalType.score:
        star(c);
      default:
        cube(c, g.index);
    }
  }
}

/// Draws any unit-square art at a fixed size.
class ArtIcon extends StatelessWidget {
  const ArtIcon(this.draw, {super.key, this.size = 32});
  final void Function(Canvas) draw;
  final double size;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(size: Size.square(size), painter: _ArtPainter(draw)),
  );
}

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.draw);
  final void Function(Canvas) draw;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width);
    draw(canvas);
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.draw != draw;
}

/// Pieces rasterised once per size, so a full board is only image copies.
class SpriteCache {
  double _px = 0;
  final Map<int, ui.Image> _images = {};

  ui.Image get(Piece p, double px) {
    if (px != _px) {
      dispose();
      _px = px;
    }
    final key = p.type.index | p.color << 4 | p.hp << 8 | p.ice << 12 | (p.locked ? 1 << 16 : 0);
    return _images[key] ??= _render(p, px.ceil());
  }

  static ui.Image _render(Piece p, int px) {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec)..scale(px.toDouble());
    PieceArt.piece(c, p.type, color: p.color, hp: p.hp, ice: p.ice, locked: p.locked);
    final pic = rec.endRecording();
    final image = pic.toImageSync(px, px);
    pic.dispose();
    return image;
  }

  void dispose() {
    for (final i in _images.values) {
      i.dispose();
    }
    _images.clear();
  }
}

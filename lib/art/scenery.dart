import 'dart:math';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Full-screen painted landscape for a world.
class SceneryPainter extends CustomPainter {
  const SceneryPainter(this.world, {this.horizon = 0.55});
  final int world;

  /// Where the far hills start, as a share of the height.
  final double horizon;

  @override
  void paint(Canvas c, Size s) {
    final w = WorldTheme.all[world];
    final full = Offset.zero & s;
    c.drawRect(
      full,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: w.sky,
        ).createShader(full),
    );
    final rng = Random(world * 31 + 5);
    final unit = s.width;

    // Sun or moon, with soft rays.
    final sun = Offset(unit * 0.8, s.height * 0.13);
    final rays = Paint()..color = Colors.white.withValues(alpha: 0.1);
    for (var i = 0; i < 12; i++) {
      final a = i * pi / 6;
      c.drawPath(
        Path()
          ..moveTo(sun.dx, sun.dy)
          ..lineTo(sun.dx + cos(a) * unit * 1.6, sun.dy + sin(a) * unit * 1.6)
          ..lineTo(sun.dx + cos(a + 0.2) * unit * 1.6, sun.dy + sin(a + 0.2) * unit * 1.6)
          ..close(),
        rays,
      );
    }
    c.drawCircle(sun, unit * 0.16, Paint()..color = Colors.white.withValues(alpha: 0.25));
    c.drawCircle(sun, unit * 0.1, Paint()..color = world == 4 ? const Color(0xFFFFF7DC) : const Color(0xFFFFF0A0));
    if (world == 4) {
      for (var i = 0; i < 60; i++) {
        c.drawCircle(
          Offset(rng.nextDouble() * s.width, rng.nextDouble() * s.height * horizon),
          0.6 + rng.nextDouble() * 1.8,
          Paint()..color = Colors.white.withValues(alpha: 0.4 + rng.nextDouble() * 0.6),
        );
      }
    }
    for (var i = 0; i < 5; i++) {
      _cloud(c, Offset(rng.nextDouble() * unit, s.height * (0.06 + i * 0.09)), unit * (0.09 + rng.nextDouble() * 0.07));
    }

    _hills(c, s, horizon, 0.07, 1.3, 0.4, w.far);
    if (world == 2 || world == 3) _peaks(c, s, rng, w);
    _hills(c, s, horizon + 0.12, 0.05, 1.7, 2.1, w.near);
    for (var i = 0; i < 7; i++) {
      _plant(
        c,
        Offset(unit * (i + 0.2 + rng.nextDouble() * 0.6) / 7, s.height * (horizon + 0.16 + rng.nextDouble() * 0.05)),
        unit * (0.1 + rng.nextDouble() * 0.05),
        w,
      );
    }
    _hills(c, s, horizon + 0.27, 0.035, 1.1, 4.0, w.ground);
    for (var i = 0; i < 46; i++) {
      final y = horizon + 0.32 + rng.nextDouble() * (0.68 - horizon);
      _flower(
        c,
        Offset(rng.nextDouble() * unit, s.height * y),
        unit * (0.01 + 0.012 * y),
        [w.accent, Colors.white, Palette.gold, const Color(0xFFFF8FB5)][rng.nextInt(4)],
        w.ground,
      );
    }
  }

  static void _cloud(Canvas c, Offset o, double r) {
    final p = Paint()..color = Colors.white.withValues(alpha: 0.75);
    var shape = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(o.dx - r * 1.4, o.dy, o.dx + r * 1.45, o.dy + r * 0.65),
          Radius.circular(r * 0.35),
        ),
      );
    for (final (dx, dy, k) in [(-0.9, 0.1, 0.55), (0.0, -0.15, 0.8), (0.9, 0.08, 0.6)]) {
      final puff = Path()..addOval(Rect.fromCircle(center: o + Offset(dx * r, dy * r), radius: r * k));
      shape = Path.combine(PathOperation.union, shape, puff);
    }
    c.drawPath(shape, p);
  }

  void _hills(Canvas c, Size s, double y, double amp, double freq, double phase, Color color) {
    final p = Path()..moveTo(0, s.height);
    for (var i = 0; i <= 40; i++) {
      final x = i / 40;
      final h = y - amp * (0.5 + 0.5 * sin(x * pi * 2 * freq + phase)) - amp * 0.3 * sin(x * pi * 5 + phase);
      p.lineTo(x * s.width, h * s.height);
    }
    p
      ..lineTo(s.width, s.height)
      ..close();
    final r = Rect.fromLTRB(0, (y - amp) * s.height, s.width, s.height);
    c.drawPath(
      p,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [lighten(color, 0.2), color, darken(color, 0.15)],
          stops: const [0, 0.25, 1],
        ).createShader(r),
    );
  }

  void _peaks(Canvas c, Size s, Random rng, WorldTheme w) {
    for (var i = 0; i < 4; i++) {
      final x = s.width * (i + 0.5) / 4, half = s.width * (0.16 + rng.nextDouble() * 0.06);
      final base = s.height * (horizon + 0.12), top = base - s.height * (0.14 + rng.nextDouble() * 0.08);
      final m = Path()
        ..moveTo(x - half, base)
        ..lineTo(x - half * 0.12, top)
        ..lineTo(x + half * 0.12, top)
        ..lineTo(x + half, base)
        ..close();
      c.drawPath(m, Paint()..color = darken(w.far, 0.14));
      c.save();
      c.clipPath(m);
      c.drawRect(Rect.fromLTRB(x + half * 0.05, top, x + half, base), Paint()..color = const Color(0x22000040));
      c.drawRect(
        Rect.fromLTRB(x - half, top, x + half, top + (base - top) * 0.28),
        Paint()..color = world == 2 ? Colors.white : const Color(0xFFFFD0A6),
      );
      c.restore();
    }
  }

  void _plant(Canvas c, Offset o, double r, WorldTheme w) {
    final trunk = Paint()
      ..color = const Color(0xFF8A5230)
      ..strokeWidth = r * 0.2
      ..strokeCap = StrokeCap.round;
    c.drawLine(o, o - Offset(0, r * 1.1), trunk);
    switch (world) {
      case 2: // snowy pine
        for (var i = 0; i < 3; i++) {
          final y = o.dy - r * (0.5 + i * 0.5), half = r * (0.75 - i * 0.18);
          c.drawPath(
            Path()
              ..moveTo(o.dx - half, y)
              ..lineTo(o.dx, y - r * 0.8)
              ..lineTo(o.dx + half, y)
              ..close(),
            Paint()..color = Color.lerp(const Color(0xFF3E8FA8), Colors.white, i * 0.35)!,
          );
        }
      case 3: // canyon cactus
        final green = Paint()
          ..color = const Color(0xFF4FB393)
          ..strokeWidth = r * 0.36
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;
        c.drawLine(o, o - Offset(0, r * 1.5), green);
        c.drawPath(
          Path()
            ..moveTo(o.dx, o.dy - r * 0.6)
            ..lineTo(o.dx + r * 0.6, o.dy - r * 0.6)
            ..lineTo(o.dx + r * 0.6, o.dy - r * 1.1),
          green..strokeWidth = r * 0.26,
        );
        c.drawCircle(o - Offset(0, r * 1.7), r * 0.16, Paint()..color = const Color(0xFFFF6FA5));
      default:
        final leaf = switch (world) {
          1 => const Color(0xFFF0862B),
          4 => const Color(0xFFB45BE0),
          _ => const Color(0xFF39A853),
        };
        for (final (dx, dy, k) in [(-0.4, 1.2, 0.5), (0.4, 1.2, 0.5), (0.0, 1.6, 0.62)]) {
          c.drawCircle(o + Offset(dx * r, -dy * r), r * k, Paint()..color = leaf);
        }
        c.drawCircle(o + Offset(-0.12 * r, -1.75 * r), r * 0.3, Paint()..color = lighten(leaf, 0.3));
    }
  }

  static void _flower(Canvas c, Offset o, double r, Color color, Color ground) {
    c.drawLine(
      o,
      o + Offset(0, r * 2.2),
      Paint()
        ..color = darken(ground, 0.25)
        ..strokeWidth = r * 0.4,
    );
    for (var i = 0; i < 5; i++) {
      final a = i * 2 * pi / 5 - pi / 2;
      c.drawCircle(o + Offset(cos(a), sin(a)) * r * 0.75, r * 0.6, Paint()..color = color);
    }
    c.drawCircle(o, r * 0.45, Paint()..color = color == Palette.gold ? Palette.poppy : Palette.gold);
  }

  @override
  bool shouldRepaint(SceneryPainter old) => old.world != world || old.horizon != horizon;
}

class Scenery extends StatelessWidget {
  const Scenery(this.world, {super.key, this.horizon = 0.55});
  final int world;
  final double horizon;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: SceneryPainter(world, horizon: horizon),
      isComplex: true,
    ),
  );
}

import 'dart:math';

import 'package:flutter/material.dart';

import '../art/characters.dart';
import '../art/piece_art.dart';
import '../l10n/strings.dart';
import '../main.dart';
import '../models/level.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'game_screen.dart';
import 'rewards_screen.dart';

/// The adventure path: ten levels per tile, climbing from the bottom up.
class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const perTile = 10;
  static const step = 98.0;
  static const tileHeight = perTile * step;
  ScrollController? _scroll;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Open with the current level in the middle of the screen.
    _scroll ??= ScrollController(
      initialScrollOffset: max(
        0,
        (StoreScope.read(context).current(levels.length) - 0.5) * step - MediaQuery.sizeOf(context).height * 0.45,
      ),
    );
  }

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final store = StoreScope.of(context);
    return Scaffold(
      body: Stack(
        children: [
          ListView.builder(
            controller: _scroll,
            reverse: true,
            padding: EdgeInsets.zero,
            itemExtent: tileHeight,
            itemCount: (levels.length / perTile).ceil(),
            itemBuilder: (context, i) => _Tile(index: i),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xB343215C), Color(0x0043215C)],
                ),
              ),
              padding: const EdgeInsets.only(bottom: 18),
              child: SafeArea(
                bottom: false,
                child: ScreenHeader(
                  title: s('map'),
                  trailing: Counter(icon: starArt, value: store.totalStars, label: s('stars', store.totalStars)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Where the path runs at height [y] steps up the map, as a share of width.
double _pathX(double y) => 0.5 + 0.27 * sin(y * 0.95);

class _Tile extends StatelessWidget {
  const _Tile({required this.index});
  final int index;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final store = StoreScope.of(context);
    final first = index * _MapScreenState.perTile + 1;
    final count = min(_MapScreenState.perTile, levels.length - first + 1);
    final world = Level.worldOf(first);
    final current = store.current(levels.length);
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        double x(int i) => _pathX(first - 1 + i + 0.5) * w;
        double y(int i) => box.maxHeight - (i + 0.5) * _MapScreenState.step;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: RepaintBoundary(child: CustomPaint(painter: _MapPainter(index, levels.length))),
            ),
            if (first % 20 == 1)
              Positioned(
                left: 0,
                right: 0,
                bottom: 4,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 5),
                    decoration: candy(darken(WorldTheme.all[world].ground, 0.1), radius: 18, lip: 4),
                    child: GameText(s(WorldTheme.all[world].nameKey), size: 19),
                  ),
                ),
              ),
            for (var i = 0; i < count; i++)
              Positioned(
                left: x(i) - 48,
                top: y(i) - 42,
                width: 96,
                height: 92,
                child: _Node(
                  level: levels[first - 1 + i],
                  stars: store.starsOf(first + i),
                  open: store.isUnlocked(first + i),
                  current: first + i == current,
                ),
              ),
            // Poppy stands beside the current level.
            for (var i = 0; i < count; i++)
              if (first + i == current)
                Positioned(
                  left: x(i) > w / 2 ? x(i) - 132 : x(i) + 42,
                  top: y(i) - 62,
                  child: const IgnorePointer(child: CharacterView(Cast.poppy, size: 92, mood: Mood.happy)),
                ),
          ],
        );
      },
    );
  }
}

class _Node extends StatelessWidget {
  const _Node({required this.level, required this.stars, required this.open, required this.current});
  final Level level;
  final int stars;
  final bool open, current;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final color = !open
        ? const Color(0xFF8C7DA3)
        : (current ? Palette.poppy : (level.id % 10 == 0 ? Palette.plum : Palette.sky));
    final name = s('level', level.id);
    return Pressable(
      onTap: open ? () => Navigator.of(context).push(gameRoute<void>(GameScreen(level: level))) : null,
      label: open ? '$name, ${s('stars', stars)}' : '$name, ${s('locked')}',
      child: Column(
        children: [
          Container(
            width: current ? 66 : 60,
            height: current ? 60 : 56,
            alignment: Alignment.center,
            decoration: candy(color, radius: 26, lip: 6).copyWith(
              border: Border.all(color: current ? Palette.gold : lighten(color, 0.55), width: current ? 4 : 2),
            ),
            child: open
                ? GameText('${level.id}', size: 25, outline: darken(color, 0.6))
                : const Icon(Icons.lock_rounded, color: Colors.white, size: 26),
          ),
          if (stars > 0)
            Transform.translate(
              offset: const Offset(0, -2),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 3; i++)
                    Transform.translate(
                      offset: Offset(0, i == 1 ? 3 : 0),
                      child: ArtIcon(i < stars ? starArt : starOffArt, size: 25),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter(this.index, this.levelCount);
  final int index;
  final int levelCount;

  @override
  void paint(Canvas c, Size s) {
    c.clipRect(Offset.zero & s);
    final first = index * _MapScreenState.perTile;
    WorldTheme theme(int tile) => WorldTheme.all[Level.worldOf(max(0, tile) * _MapScreenState.perTile + 1)];
    final here = theme(index), above = theme(index + 1), below = theme(index - 1);
    Color land(WorldTheme t) => Color.lerp(t.near, t.far, 0.35)!;
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            Color.lerp(land(below), land(here), 0.5)!,
            land(here),
            land(here),
            Color.lerp(land(here), land(above), 0.5)!,
          ],
          stops: const [0, 0.12, 0.88, 1],
        ).createShader(Offset.zero & s),
    );
    final rng = Random(index * 77 + 3);
    // Soft patches of ground.
    for (var i = 0; i < 14; i++) {
      c.drawOval(
        Rect.fromCenter(
          center: Offset(rng.nextDouble() * s.width, 60 + rng.nextDouble() * (s.height - 120)),
          width: s.width * (0.2 + rng.nextDouble() * 0.3),
          height: 40 + rng.nextDouble() * 50,
        ),
        Paint()..color = (i.isEven ? Colors.white : here.ground).withValues(alpha: 0.14),
      );
    }

    // The path runs past both edges so tiles join up.
    final path = Path();
    for (var i = -2; i <= _MapScreenState.perTile * 4 + 2; i++) {
      final step = i / 4;
      final o = Offset(_pathX(first + step) * s.width, s.height - step * _MapScreenState.step);
      i == -2 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    Paint line(Color color, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    c.drawPath(path.shift(const Offset(0, 5)), line(darken(here.ground, 0.3).withValues(alpha: 0.5), 46));
    c.drawPath(path, line(const Color(0xFFFFE9B8), 44));
    c.drawPath(path, line(const Color(0xFFF6CF8B), 32));
    for (final m in path.computeMetrics()) {
      for (var d = 10.0; d < m.length; d += 26) {
        final t = m.getTangentForOffset(d);
        if (t != null) c.drawCircle(t.position, 3.2, Paint()..color = const Color(0xFFFFF6DC));
      }
    }

    // Scenery, kept clear of the path.
    for (var i = 0; i < 46; i++) {
      final o = Offset(rng.nextDouble() * s.width, 40 + rng.nextDouble() * (s.height - 80));
      final away = (o.dx - _pathX(first + (s.height - o.dy) / _MapScreenState.step) * s.width).abs();
      if (away < 78) continue;
      _decor(c, o, rng, here);
    }
  }

  void _decor(Canvas c, Offset o, Random rng, WorldTheme w) {
    final r = 9.0 + rng.nextDouble() * 6;
    void shadow(double k) => c.drawOval(
      Rect.fromCenter(center: o, width: r * 2.4 * k, height: r * 0.8 * k),
      Paint()..color = const Color(0x33200A40),
    );
    final world = WorldTheme.all.indexOf(w);
    switch (rng.nextInt(3)) {
      case 0: // tree, shaped by the world
        shadow(1.3);
        c.drawRect(
          Rect.fromCenter(center: o - Offset(0, r * 0.8), width: r * 0.5, height: r * 1.8),
          Paint()..color = const Color(0xFF8A5230),
        );
        final leaf = const [
          Color(0xFF2E9E4B),
          Color(0xFFE8752A),
          Color(0xFF4F9DBB),
          Color(0xFF3FA788),
          Color(0xFFB45BE0),
        ][world];
        if (world == 2) {
          for (var i = 0; i < 3; i++) {
            final y = o.dy - r * (1.2 + i * 0.9), half = r * (1.5 - i * 0.35);
            c.drawPath(
              Path()
                ..moveTo(o.dx - half, y)
                ..lineTo(o.dx, y - r * 1.5)
                ..lineTo(o.dx + half, y)
                ..close(),
              Paint()..color = Color.lerp(leaf, Colors.white, i * 0.4)!,
            );
          }
        } else {
          for (final (dx, dy, k) in [(-0.8, 2.0, 1.0), (0.8, 2.0, 1.0), (0.0, 2.9, 1.2)]) {
            c.drawCircle(o + Offset(dx * r, -dy * r), r * k, Paint()..color = leaf);
          }
          c.drawCircle(o + Offset(-r * 0.3, -r * 3.2), r * 0.55, Paint()..color = lighten(leaf, 0.3));
        }
      case 1: // boulder
        shadow(1);
        c.drawOval(
          Rect.fromCenter(center: o - Offset(0, r * 0.5), width: r * 2.2, height: r * 1.5),
          Paint()..color = darken(w.far, 0.25),
        );
        c.drawOval(
          Rect.fromCenter(center: o - Offset(r * 0.3, r * 0.75), width: r * 1.1, height: r * 0.6),
          Paint()..color = lighten(w.far, 0.3),
        );
      default: // flowers
        for (var k = 0; k < 3; k++) {
          final f = o + Offset((k - 1) * r * 1.3, k.isOdd ? -r * 0.6 : 0);
          final color = [w.accent, Colors.white, const Color(0xFFFF8FB5)][k];
          for (var i = 0; i < 5; i++) {
            final a = i * 2 * pi / 5;
            c.drawCircle(f + Offset(cos(a), sin(a)) * r * 0.32, r * 0.27, Paint()..color = color);
          }
          c.drawCircle(f, r * 0.2, Paint()..color = Palette.gold);
        }
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) => old.index != index;
}

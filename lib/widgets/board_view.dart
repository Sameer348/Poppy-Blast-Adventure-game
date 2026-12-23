import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../art/piece_art.dart';
import '../game/board.dart';
import '../game/game_session.dart';
import '../l10n/strings.dart';
import '../models/booster.dart';
import '../models/piece.dart';
import '../services/audio_service.dart';
import '../theme/app_theme.dart';

/// The animated board. Rules run instantly in [GameSession]; this widget then
/// plays the result back: blasts at their times, then falling pieces.
class BoardView extends StatefulWidget {
  const BoardView({
    super.key,
    required this.session,
    required this.armed,
    required this.onMove,
    required this.onSettled,
  });

  final GameSession session;

  /// Booster waiting for a target, if any.
  final BoosterType? armed;

  /// After every valid tap. [used] is the booster that was fired.
  final void Function(MoveResult result, BoosterType? used) onMove;

  /// When everything has stopped moving.
  final VoidCallback onSettled;

  @override
  State<BoardView> createState() => BoardViewState();
}

/// A piece as currently drawn, which may lag behind the rules.
class _Vis {
  _Vis(this.piece, this.x, this.y) : ty = y;
  Piece piece;
  double x, y, ty;
  double v = 0;

  /// Counts down after landing, for the squash.
  double squash = 0;
  double shake = 0;
  double wiggle = 0;
  double grow = 0;

  // Sliding into a new power-up.
  double merge = -1;
  double fromX = 0, fromY = 0;
  Offset into = Offset.zero;
}

class _Particle {
  _Particle(this.x, this.y, this.vx, this.vy, this.life, this.size, this.color, this.shape) : max = life;
  double x, y, vx, vy, life, size;
  final double max;
  final Color color;

  /// 0 petal, 1 shard, 2 spark.
  final int shape;
}

class _Effect {
  _Effect(this.type, this.x, this.y, this.start, this.length, this.color);
  final FxType type;
  final double x, y, start, length;
  final Color color;
}

class _Popup {
  _Popup(this.text, this.x, this.y, this.start);
  final TextPainter text;
  final double x, y, start;
}

class BoardViewState extends State<BoardView> with SingleTickerProviderStateMixin {
  static const _gravity = 62.0, _maxFall = 24.0;

  late final Ticker _ticker = createTicker(_tick);
  final _frame = ValueNotifier(0);
  final _sprites = SpriteCache();
  final _rng = Random();
  final Map<int, _Vis> _vis = {};
  final List<({double at, void Function() run})> _events = [];
  final List<_Particle> _particles = [];
  final List<_Effect> _effects = [];
  final List<_Popup> _popups = [];
  Map<int, PieceType> _hints = {};
  Duration _last = Duration.zero;
  double _now = 0;
  double _shakeUntil = 0;

  /// Blasts are still playing, so the board on screen is out of date.
  bool _resolving = false;
  bool _busy = false;
  Timer? _idle;
  bool _calm = false;

  Board get _board => widget.session.board;

  @override
  void initState() {
    super.initState();
    // Opening: the whole board drops in.
    for (final x in _board.allCells) {
      final p = _board.at(x);
      if (p == null) continue;
      _vis[p.id] = _Vis(p.copy(), x.c.toDouble(), x.r - _board.rows - 1.0 - x.c * 0.15)..ty = x.r.toDouble();
    }
    _busy = true;
    _findHints();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _calm = MediaQuery.disableAnimationsOf(context);
    if (_busy) _wake();
  }

  @override
  void dispose() {
    _idle?.cancel();
    _ticker.dispose();
    _frame.dispose();
    _sprites.dispose();
    for (final p in _popups) {
      p.text.dispose();
    }
    super.dispose();
  }

  // ---- Input ----

  void _tapAt(Offset cell) {
    final x = (r: cell.dy.floor(), c: cell.dx.floor());
    if (_resolving || !_board.inside(x)) return;
    final p = _board.at(x);
    final vis = p == null ? null : _vis[p.id];
    // Pieces can be tapped while the board is still falling, but only once
    // they are about where they will land.
    if (vis != null && (vis.y - vis.ty).abs() > 0.6) return;
    final armed = widget.armed;
    final res = armed == null ? widget.session.tap(x) : widget.session.useBooster(armed, x);
    if (res == null) {
      if (vis != null && widget.session.status == GameStatus.playing) {
        vis.shake = 0.3;
        AudioService.instance.play(Sfx.nope);
        _wake();
      }
      return;
    }
    AudioService.instance.haptic(strong: res.fx.length > 8);
    play(res, at: x);
    widget.onMove(res, armed);
  }

  /// Plays back a result from the rules.
  void play(MoveResult res, {Cell? at}) {
    _idle?.cancel();
    _resolving = true;
    _busy = true;
    _hints = {};
    final t0 = _now;
    for (final f in res.fx) {
      _events.add((at: t0 + f.t, run: () => _show(f, at)));
    }
    _events
      ..add((at: t0 + res.settleAt + 0.08, run: _settle))
      ..sort((a, b) => a.at.compareTo(b.at));
    if (at != null && res.score > 0) _popup('+${res.score}', at.c + 0.5, at.r + 0.5);
    if (res.shuffled) {
      final word = Strings.of(context)('shuffle');
      _events.add((at: t0 + res.settleAt + 0.1, run: () => _popup(word, _board.cols / 2, _board.rows / 2, big: true)));
      _events.sort((a, b) => a.at.compareTo(b.at));
    }
    _wake();
  }

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  // ---- Playback ----

  void _show(Fx f, Cell? tapped) {
    final audio = AudioService.instance;
    final x = f.cell.c.toDouble(), y = f.cell.r.toDouble();
    final color = Palette.cubes[f.color];
    final vis = _vis[f.id];
    void effect(double length) => _effects.add(_Effect(f.type, x, y, _now, length, color));
    switch (f.type) {
      case FxType.pop:
        _vis.remove(f.id);
        _burst(x, y, color, 7, 0);
        audio.play(Sfx.values[Sfx.pop0.index + _rng.nextInt(4)]);
      case FxType.merge:
        if (vis != null && tapped != null) {
          vis
            ..merge = 0
            ..fromX = vis.x
            ..fromY = vis.y
            ..into = Offset(tapped.c.toDouble(), tapped.r.toDouble());
        }
        audio.play(Sfx.pop1);
      case FxType.create:
        _vis[f.id!] = _Vis(f.piece!.copy(), x, y)..grow = 0.25;
        _burst(x, y, Palette.gold, 8, 2);
        audio.play(Sfx.create);
      case FxType.rocketH || FxType.rocketV:
        effect(0.45);
        audio.play(Sfx.rocket);
      case FxType.bomb || FxType.bigBomb:
        effect(0.45);
        _burst(x, y, Palette.gold, 22, 2);
        _shakeUntil = _now + 0.25;
        audio
          ..play(Sfx.bomb)
          ..haptic(strong: true);
      case FxType.rainbow:
        effect(0.7);
        for (final c in Palette.cubes) {
          _burst(x, y, c, 5, 2);
        }
        audio.play(Sfx.rainbow);
      case FxType.hammer:
        effect(0.42);
        _events
          ..add((at: _now + 0.28, run: () => audio.play(Sfx.hammer)))
          ..sort((a, b) => a.at.compareTo(b.at));
      case FxType.woodHit:
        vis?.piece.hp--;
        vis?.shake = 0.25;
        _burst(x, y, const Color(0xFFD9934E), 5, 1);
        audio.play(Sfx.wood);
      case FxType.woodBreak:
        _vis.remove(f.id);
        _burst(x, y, const Color(0xFFD9934E), 12, 1);
        audio.play(Sfx.wood);
      case FxType.stoneBreak:
        _vis.remove(f.id);
        _burst(x, y, const Color(0xFF97A2BF), 14, 1);
        audio.play(Sfx.stone);
      case FxType.iceHit || FxType.iceBreak:
        vis?.piece.ice--;
        _burst(x, y, const Color(0xFFCFF3FF), f.type == FxType.iceBreak ? 12 : 6, 1);
        audio.play(Sfx.ice);
      case FxType.unlock:
        vis?.piece.locked = false;
        vis?.squash = 0.2;
        _burst(x, y, Palette.gold, 9, 1);
        audio.play(Sfx.unlock);
      case FxType.acorn:
        _vis.remove(f.id);
        _burst(x, y, Palette.gold, 16, 2);
        audio.play(Sfx.acorn);
    }
  }

  /// Blasts are over: point every piece at its new cell.
  void _settle() {
    final spawned = <int, int>{};
    final alive = <int>{};
    for (var c = 0; c < _board.cols; c++) {
      for (var r = _board.rows - 1; r >= 0; r--) {
        final p = _board.cells[r][c];
        if (p == null) continue;
        alive.add(p.id);
        final vis = _vis[p.id];
        if (vis != null) {
          vis
            ..piece = p.copy()
            ..ty = r.toDouble();
        } else {
          final n = spawned[c] = (spawned[c] ?? 0) + 1;
          _vis[p.id] = _Vis(p.copy(), c.toDouble(), -n - 0.2)..ty = r.toDouble();
        }
      }
    }
    // Acorns being collected fall to the floor of their column first.
    for (final v in _vis.values) {
      if (!alive.contains(v.piece.id) && v.piece.type == PieceType.acorn) {
        v.ty = _board.allCells
            .where((x) => x.c == v.x.round() && !_board.hole[x.r][x.c])
            .fold(0, (a, x) => max(a, x.r))
            .toDouble();
      }
    }
    _resolving = false;
    _findHints();
  }

  void _findHints() {
    _hints = {
      for (final g in _board.groups())
        if (Board.powerFor(g.length) case final power?)
          for (final x in g) _board.at(x)!.id: power,
    };
  }

  void _tick(Duration elapsed) {
    // Clamp long gaps, such as returning from the background.
    final dt = min((elapsed - _last).inMicroseconds / 1e6, 1 / 30);
    _last = elapsed;
    _now += dt;
    while (_events.isNotEmpty && _events.first.at <= _now) {
      _events.removeAt(0).run();
    }
    var moving = _events.isNotEmpty;

    final gone = <int>[];
    for (final e in _vis.entries) {
      final v = e.value;
      if (v.merge >= 0) {
        v.merge += dt / 0.16;
        final t = Motion.inOut.transform(v.merge.clamp(0, 1));
        v
          ..x = v.fromX + (v.into.dx - v.fromX) * t
          ..y = v.fromY + (v.into.dy - v.fromY) * t;
        if (v.merge >= 1) gone.add(e.key);
        moving = true;
        continue;
      }
      if (v.y < v.ty) {
        v.v = min(v.v + _gravity * dt, _maxFall);
        v.y += v.v * dt;
        moving = true;
        if (v.y >= v.ty) {
          v
            ..y = v.ty
            ..squash = v.v > 6 ? 0.18 : 0
            ..v = 0;
        }
      } else {
        v.y = v.ty;
      }
      v
        ..squash = max(0, v.squash - dt)
        ..shake = max(0, v.shake - dt)
        ..wiggle = max(0, v.wiggle - dt)
        ..grow = max(0, v.grow - dt);
      if (v.squash + v.shake + v.wiggle + v.grow > 0) moving = true;
    }
    gone.forEach(_vis.remove);

    for (final p in _particles) {
      p
        ..life -= dt
        ..vy += 16 * dt
        ..x += p.vx * dt
        ..y += p.vy * dt;
    }
    _particles.removeWhere((p) => p.life <= 0);
    _effects.removeWhere((e) => _now > e.start + e.length);
    _popups.removeWhere((p) {
      if (_now < p.start + 0.9) return false;
      p.text.dispose();
      return true;
    });
    _frame.value++;

    if (!moving && _busy) {
      _busy = false;
      widget.onSettled();
      _restartIdle();
    }
    if (!moving && !_busy && _particles.isEmpty && _effects.isEmpty && _popups.isEmpty && _events.isEmpty) {
      _ticker.stop();
    }
  }

  /// Nudges the biggest group after a pause.
  void _restartIdle() {
    _idle?.cancel();
    _idle = Timer(const Duration(seconds: 6), () {
      if (!mounted || _busy || widget.session.status != GameStatus.playing) return;
      final groups = _board.groups()..sort((a, b) => b.length - a.length);
      final cells = groups.isNotEmpty
          ? groups.first
          : _board.allCells.where((x) => _board.at(x)?.isPower ?? false).take(1);
      for (final x in cells) {
        _vis[_board.at(x)!.id]?.wiggle = 0.8;
      }
      _wake();
      _restartIdle();
    });
  }

  void _burst(double x, double y, Color color, int n, int shape) {
    if (_calm) return;
    for (var i = 0; i < n && _particles.length < 320; i++) {
      final a = _rng.nextDouble() * 2 * pi, v = 1.5 + _rng.nextDouble() * 4.5;
      _particles.add(
        _Particle(
          x + 0.5,
          y + 0.5,
          cos(a) * v,
          sin(a) * v - 2.5,
          0.35 + _rng.nextDouble() * 0.4,
          0.07 + _rng.nextDouble() * 0.1,
          _rng.nextInt(3) == 0 ? lighten(color, 0.45) : color,
          shape,
        ),
      );
    }
  }

  void _popup(String text, double x, double y, {bool big = false}) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Fredoka',
          fontSize: big ? 44 : 26,
          color: Colors.white,
          shadows: const [
            Shadow(color: Palette.ink, blurRadius: 6),
            Shadow(color: Palette.ink, blurRadius: 3),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    _popups.add(_Popup(painter, x, y, _now));
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return AspectRatio(
      aspectRatio: _board.cols / _board.rows,
      child: LayoutBuilder(
        builder: (context, box) {
          final cell = box.maxWidth / _board.cols;
          return Semantics(
            label: s('board'),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _tapAt(d.localPosition / cell),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(child: CustomPaint(painter: _TrayPainter(_board, widget.armed != null))),
                  RepaintBoundary(
                    child: CustomPaint(painter: _PiecesPainter(this, MediaQuery.devicePixelRatioOf(context))),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The board tray: a wooden rim hugging the playable cells.
class _TrayPainter extends CustomPainter {
  _TrayPainter(this.board, this.armed);
  final Board board;
  final bool armed;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / board.cols;
    Path cells(double grow, double radius) {
      final p = Path();
      for (final x in board.allCells) {
        if (board.hole[x.r][x.c]) continue;
        p.addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x.c * cell, x.r * cell, cell, cell).inflate(grow),
            Radius.circular(radius),
          ),
        );
      }
      return p;
    }

    canvas.drawPath(
      cells(cell * 0.2, cell * 0.36).shift(Offset(0, cell * 0.12)),
      Paint()..color = const Color(0x66200A40),
    );
    canvas.drawPath(
      cells(cell * 0.19, cell * 0.36),
      Paint()..color = armed ? const Color(0xFFB86A00) : const Color(0xFF7A3E9E),
    );
    canvas.drawPath(cells(cell * 0.13, cell * 0.3), Paint()..color = armed ? Palette.gold : const Color(0xFFE9B6FF));
    canvas.drawPath(cells(cell * 0.05, cell * 0.24), Paint()..color = Palette.board);
    // Where four cells meet, their rounded corners would leave a gap.
    bool open(int r, int c) => !board.hole[r][c];
    for (var r = 1; r < board.rows; r++) {
      for (var c = 1; c < board.cols; c++) {
        if (open(r, c) && open(r - 1, c) && open(r, c - 1) && open(r - 1, c - 1)) {
          canvas.drawRect(
            Rect.fromCenter(center: Offset(c * cell, r * cell), width: cell * 0.4, height: cell * 0.4),
            Paint()..color = Palette.board,
          );
        }
      }
    }
    for (final x in board.allCells) {
      if (board.hole[x.r][x.c]) continue;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x.c * cell, x.r * cell, cell, cell).deflate(cell * 0.03),
          Radius.circular(cell * 0.2),
        ),
        Paint()..color = (x.r + x.c).isEven ? const Color(0x24FFFFFF) : const Color(0x14FFFFFF),
      );
    }
  }

  @override
  bool shouldRepaint(_TrayPainter old) => old.board != board || old.armed != armed;
}

class _PiecesPainter extends CustomPainter {
  _PiecesPainter(this.s, this.dpr) : super(repaint: s._frame);
  final BoardViewState s;
  final double dpr;

  static final _image = Paint()..filterQuality = FilterQuality.medium;

  @override
  void paint(Canvas canvas, Size size) {
    final board = s._board;
    final cell = size.width / board.cols;
    final px = (cell * dpr).ceilToDouble();
    final now = s._now;
    if (now < s._shakeUntil && !s._calm) {
      final k = (s._shakeUntil - now) / 0.25 * cell * 0.1;
      canvas.translate(sin(now * 90) * k, cos(now * 70) * k);
    }

    canvas.save();
    // Refills appear from behind the rim, and slide unseen behind holes.
    final clip = Path();
    for (final x in board.allCells) {
      if (!board.hole[x.r][x.c]) clip.addRect(Rect.fromLTWH(x.c * cell, x.r * cell, cell, cell).inflate(cell * 0.04));
    }
    canvas.clipPath(clip);
    for (final v in s._vis.values) {
      if (v.y < -1) continue;
      var sx = 1.0, sy = 1.0, turn = 0.0, dx = 0.0;
      if (!s._calm) {
        if (v.squash > 0) {
          final k = sin(v.squash / 0.18 * pi) * 0.1;
          sx += k;
          sy -= k;
        }
        if (v.shake > 0) dx = sin(v.shake * 60) * 0.06 * (v.shake / 0.3);
        if (v.wiggle > 0) {
          turn = sin(v.wiggle * 22) * 0.09;
          sx = sy = 1 + 0.06 * sin(v.wiggle / 0.8 * pi);
        }
        if (v.grow > 0) {
          final t = 1 - v.grow / 0.25;
          sx = sy = 0.6 + 0.4 * t + 0.22 * sin(t * pi);
        }
      }
      canvas.save();
      canvas.translate((v.x + 0.5 + dx) * cell, (v.y + 0.5) * cell + (sy < 1 ? (1 - sy) * cell / 2 : 0));
      if (turn != 0) canvas.rotate(turn);
      canvas.scale(sx * 0.97, sy * 0.97);
      final dst = Rect.fromCenter(center: Offset.zero, width: cell, height: cell);
      _sprite(canvas, v.piece, px, dst);
      final hint = s._hints[v.piece.id];
      if (hint != null && v.merge < 0) {
        final o = Offset(cell * 0.24, -cell * 0.24);
        canvas.drawCircle(o, cell * 0.2, Paint()..color = const Color(0xE643215C));
        _sprite(canvas, Piece(0, hint), px, Rect.fromCenter(center: o, width: cell * 0.32, height: cell * 0.32));
      }
      canvas.restore();
    }
    canvas.restore();

    for (final e in s._effects) {
      _effect(canvas, e, ((now - e.start) / e.length).clamp(0.0, 1.0), cell, size);
    }
    for (final p in s._particles) {
      final a = (p.life / p.max).clamp(0.0, 1.0);
      final paint = Paint()..color = p.color.withValues(alpha: a);
      final o = Offset(p.x * cell, p.y * cell);
      final r = p.size * cell * (0.5 + a * 0.5);
      switch (p.shape) {
        case 0:
          canvas.drawOval(Rect.fromCenter(center: o, width: r * 2.2, height: r * 1.5), paint);
        case 1:
          canvas.drawPath(
            Path()
              ..moveTo(o.dx - r, o.dy + r * 0.7)
              ..lineTo(o.dx + r * 0.2, o.dy - r)
              ..lineTo(o.dx + r, o.dy + r * 0.5)
              ..close(),
            paint,
          );
        default:
          canvas.drawCircle(o, r * 0.7, paint);
      }
    }
    for (final p in s._popups) {
      final t = ((now - p.start) / 0.9).clamp(0.0, 1.0);
      final w = p.text.width, h = p.text.height;
      final x = (p.x * cell).clamp(w / 2, max(w / 2, size.width - w / 2)).toDouble();
      final k = t > 0.7 ? (1 - t) / 0.3 : 1.0;
      canvas.save();
      canvas.translate(x, p.y * cell - (s._calm ? 0 : Motion.out.transform(t) * cell * 1.2));
      canvas.scale(max(0.01, k));
      p.text.paint(canvas, Offset(-w / 2, -h / 2));
      canvas.restore();
    }
  }

  void _sprite(Canvas c, Piece p, double px, Rect dst) {
    final image = s._sprites.get(p, px);
    c.drawImageRect(image, Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()), dst, _image);
  }

  void _effect(Canvas c, _Effect e, double t, double cell, Size size) {
    final o = Offset((e.x + 0.5) * cell, (e.y + 0.5) * cell);
    final fade = 1 - t;
    switch (e.type) {
      case FxType.rocketH || FxType.rocketV:
        c.save();
        c.translate(o.dx, o.dy);
        if (e.type == FxType.rocketV) c.rotate(pi / 2);
        final reach = Motion.out.transform(t) * cell * 11;
        final beam = Rect.fromCenter(center: Offset.zero, width: reach * 2, height: cell * 0.55 * fade);
        c.drawRRect(
          RRect.fromRectAndRadius(beam, Radius.circular(cell)),
          Paint()..color = Palette.gold.withValues(alpha: 0.55 * fade),
        );
        c.drawRRect(
          RRect.fromRectAndRadius(beam.deflate(beam.height * 0.28), Radius.circular(cell)),
          Paint()..color = Colors.white.withValues(alpha: fade),
        );
        for (final side in [-1.0, 1.0]) {
          final tip = Offset(side * reach, 0);
          c.drawPath(
            Path()
              ..moveTo(tip.dx + side * cell * 0.5, 0)
              ..lineTo(tip.dx - side * cell * 0.15, -cell * 0.3)
              ..lineTo(tip.dx - side * cell * 0.15, cell * 0.3)
              ..close(),
            Paint()..color = Palette.poppy,
          );
        }
        c.restore();
      case FxType.bomb || FxType.bigBomb:
        final r = cell * (e.type == FxType.bigBomb ? 4 : 2.8) * Motion.out.transform(t);
        c.drawCircle(o, r, Paint()..color = const Color(0xFFFFF2B8).withValues(alpha: 0.6 * fade * fade));
        c.drawCircle(
          o,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = cell * 0.45 * fade
            ..color = Palette.gold.withValues(alpha: fade),
        );
        c.drawCircle(
          o,
          r * 0.75,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = cell * 0.25 * fade
            ..color = Palette.poppy.withValues(alpha: fade),
        );
      case FxType.rainbow:
        for (var i = 0; i < 12; i++) {
          final a = i * pi / 6 + (s._calm ? 0 : t * 2);
          c.drawLine(
            o,
            o + Offset(cos(a), sin(a)) * cell * 6 * Motion.out.transform(t),
            Paint()
              ..strokeWidth = cell * 0.22 * fade
              ..strokeCap = StrokeCap.round
              ..color = Palette.cubes[i % 6].withValues(alpha: 0.8 * fade),
          );
        }
        c.drawCircle(o, cell * 1.1 * fade, Paint()..color = Colors.white.withValues(alpha: fade));
      case FxType.hammer:
        // Lift, then strike.
        final a = t < 0.45 ? -0.9 * Motion.out.transform(t / 0.45) : -0.9 + 1.2 * ((t - 0.45) / 0.25).clamp(0.0, 1.0);
        c.save();
        c.translate(o.dx + cell * 0.7, o.dy + cell * 0.5);
        c.rotate(s._calm ? 0 : -a - 0.6);
        c.scale(cell * 1.5);
        c.translate(-0.75, -0.9);
        PieceArt.hammer(c);
        c.restore();
      default:
        break;
    }
  }

  @override
  bool shouldRepaint(_PiecesPainter old) => old.s != s || old.dpr != dpr;
}

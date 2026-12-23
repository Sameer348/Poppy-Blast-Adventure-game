import 'package:poppy_blast_adventure/game/board.dart';
import 'package:poppy_blast_adventure/game/game_session.dart';
import 'package:poppy_blast_adventure/models/level.dart';
import 'package:poppy_blast_adventure/models/piece.dart';

/// A sensible one-move-ahead player, used to balance and verify levels.
/// It judges each tap on a copy of the board with different refills, so it
/// never sees the future and never uses boosters.
Cell? pickMove(GameSession s, int salt) {
  final b = s.board;
  final options = [
    for (final g in b.groups()) g.first,
    for (final x in b.allCells)
      if (b.at(x)?.isPower ?? false) x,
  ];
  Cell? best;
  var bestValue = double.negativeInfinity;
  for (final x in options) {
    final copy = b.clone(salt);
    final res = copy.tap(x)!;
    var v = 0.0;
    for (final e in res.cleared.entries) {
      final left = s.remaining[e.key] ?? 0;
      final useful = e.value < left ? e.value : left;
      v += useful * (e.key.isColor ? 1 : 3.5);
    }
    if ((s.remaining[GoalType.score] ?? 0) > 0) v += res.score / 120;
    v += _stock(copy) - _stock(b) + _setup(copy, s.remaining) + x.r * 0.05 + (x.c * 7 + salt * 13) % 11 * 0.04;
    if (s.remaining.containsKey(GoalType.acorn)) v += (_acornDepth(b) - _acornDepth(copy)) * 1.2;
    if (v > bestValue) {
      bestValue = v;
      best = x;
    }
  }
  return best;
}

double _stock(Board b) {
  var v = 0.0;
  for (final x in b.allCells) {
    v += switch (b.at(x)?.type) {
      PieceType.rocketH || PieceType.rocketV => 2.2,
      PieceType.bomb => 4,
      PieceType.rainbow => 6,
      _ => 0,
    };
  }
  return v < 8 ? v : 8; // a big enough stock is there to be fired
}

/// How well the board is set up for the next move: groups that would clear an
/// objective, and power-ups lined up with stone.
double _setup(Board b, Map<GoalType, int> need) {
  bool wants(GoalType g) => (need[g] ?? 0) > 0;
  var v = 0.0;
  for (final g in b.groups()) {
    final color = b.at(g.first)!.color;
    if (wants(GoalType.values[color])) v += g.length * g.length * 0.06;
    final touched = <Cell>{};
    for (final x in g) {
      for (final n in Board.around(x)) {
        final p = b.at(n);
        if (p == null || !touched.add(n)) continue;
        if (p.type == PieceType.wood && wants(GoalType.wood)) v += 0.5;
        if (p.ice > 0 && wants(GoalType.ice)) v += 0.5;
        if (p.locked && p.color == color && wants(GoalType.lock)) v += 1.2;
      }
      if (wants(GoalType.acorn)) {
        for (var r = x.r - 1; r >= 0; r--) {
          if (b.cells[r][x.c]?.type == PieceType.acorn) v += 0.7;
        }
      }
    }
  }
  if (!wants(GoalType.stone) && !wants(GoalType.lock)) return v;
  for (final x in b.allCells) {
    final p = b.at(x);
    if (p == null || !p.isPower) continue;
    for (final y in b.allCells) {
      final q = b.at(y);
      if (q == null || !(q.type == PieceType.stone || q.locked)) continue;
      final reach = switch (p.type) {
        PieceType.rocketH => x.r == y.r,
        PieceType.rocketV => x.c == y.c,
        PieceType.bomb => (x.r - y.r).abs() <= 2 && (x.c - y.c).abs() <= 2,
        _ => false,
      };
      if (reach) v += 0.8;
    }
  }
  return v;
}

/// Pieces still sitting below the acorns.
int _acornDepth(Board b) {
  var n = 0;
  for (final x in b.allCells) {
    if (b.at(x)?.type != PieceType.acorn) continue;
    for (var r = x.r + 1; r < b.rows; r++) {
      if (!b.hole[r][x.c]) n++;
    }
  }
  return n;
}

/// Plays a whole attempt. Returns the finished session.
GameSession play(Level level, int seed) {
  final s = GameSession(level, seed: seed);
  var salt = seed * 7919 + 1;
  while (s.status == GameStatus.playing) {
    s.tap(pickMove(s, salt++)!);
  }
  return s;
}

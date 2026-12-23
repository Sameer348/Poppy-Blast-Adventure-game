import 'dart:math';

import '../models/level.dart';
import '../models/piece.dart';

typedef Cell = ({int r, int c});

enum FxType {
  /// Cube popped (by a match or a blast).
  pop,

  /// Cube pulled into the tapped cell to form a power-up.
  merge,
  rocketH,
  rocketV,
  bomb,
  bigBomb,
  rainbow,
  hammer,
  woodHit,
  woodBreak,
  iceHit,
  iceBreak,
  unlock,
  stoneBreak,
  acorn,
  create,
}

/// Something visible that happened during a move, [t] seconds after the tap.
class Fx {
  const Fx(this.type, this.cell, this.t, {this.color = 0, this.id, this.piece});
  final FxType type;
  final Cell cell;
  final double t;
  final int color;

  /// The piece this happened to, if any.
  final int? id;

  /// For [FxType.create]: a snapshot of the new piece.
  final Piece? piece;
}

class MoveResult {
  final List<Fx> fx = [];
  final Map<GoalType, int> cleared = {};
  int score = 0;
  bool shuffled = false;

  /// When every blast has finished and pieces may fall.
  double settleAt = 0;

  void add(Fx f) {
    fx.add(f);
    settleAt = max(settleAt, f.t);
  }

  void clear(GoalType g) => cleared[g] = (cleared[g] ?? 0) + 1;
}

/// The rules of the game: pure logic, no Flutter.
class Board {
  Board(Level level, int seed)
    : rows = level.rows,
      cols = level.cols,
      palette = level.palette,
      _rng = Random(seed),
      hole = [
        for (final row in level.grid) [for (final ch in row.split('')) ch == '#'],
      ],
      cells = [for (final row in level.grid) List<Piece?>.filled(row.length, null)] {
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        cells[r][c] = switch (level.grid[r][c]) {
          '#' => null,
          'w' => _new(PieceType.wood),
          'W' => _new(PieceType.wood)..hp = 2,
          's' => _new(PieceType.stone),
          'a' => _new(PieceType.acorn),
          'i' => _cube()..ice = 1,
          'I' => _cube()..ice = 2,
          'l' => _cube()..locked = true,
          _ => _cube(),
        };
      }
    }
    _ensureMove();
  }

  Board._copy(Board b, int seed)
    : rows = b.rows,
      cols = b.cols,
      palette = b.palette,
      _rng = Random(seed),
      hole = b.hole,
      _nextId = b._nextId,
      cells = [
        for (final row in b.cells) [for (final p in row) p?.copy()],
      ];

  /// A copy whose future refills differ, so a planner cannot peek ahead.
  Board clone(int seed) => Board._copy(this, seed);

  static const rocketSize = 5, bombSize = 7, rainbowSize = 9;

  final int rows, cols;
  final List<int> palette;
  final List<List<bool>> hole;
  final List<List<Piece?>> cells;
  final Random _rng;
  int _nextId = 1;

  Piece _new(PieceType t, {int color = 0}) => Piece(_nextId++, t, color: color);
  int _anyColor() => palette[_rng.nextInt(palette.length)];
  Piece _cube() => _new(PieceType.cube, color: _anyColor());

  Piece? at(Cell x) => inside(x) ? cells[x.r][x.c] : null;
  bool inside(Cell x) => x.r >= 0 && x.c >= 0 && x.r < rows && x.c < cols;

  Iterable<Cell> get allCells sync* {
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        yield (r: r, c: c);
      }
    }
  }

  /// The four neighbours of a cell (some may be off the board).
  static List<Cell> around(Cell x) => [
    (r: x.r - 1, c: x.c),
    (r: x.r + 1, c: x.c),
    (r: x.r, c: x.c - 1),
    (r: x.r, c: x.c + 1),
  ];

  Set<Cell> _flood(Cell start, bool Function(Piece) same) {
    final seen = {start};
    final todo = [start];
    while (todo.isNotEmpty) {
      for (final n in around(todo.removeLast())) {
        final p = at(n);
        if (p != null && same(p) && seen.add(n)) todo.add(n);
      }
    }
    return seen;
  }

  /// Connected cubes of the same colour, or empty when [x] is not a free cube.
  Set<Cell> groupAt(Cell x) {
    final p = at(x);
    if (p == null || !p.isFreeCube) return const {};
    return _flood(x, (q) => q.isFreeCube && q.color == p.color);
  }

  /// Every blastable group (two or more cubes).
  List<Set<Cell>> groups() {
    final seen = <Cell>{};
    final out = <Set<Cell>>[];
    for (final x in allCells) {
      if (seen.contains(x)) continue;
      final g = groupAt(x);
      seen.addAll(g);
      if (g.length >= 2) out.add(g);
    }
    return out;
  }

  /// The power-up a group of [size] leaves behind.
  static PieceType? powerFor(int size, {bool vertical = false}) {
    if (size >= rainbowSize) return PieceType.rainbow;
    if (size >= bombSize) return PieceType.bomb;
    if (size >= rocketSize) return vertical ? PieceType.rocketV : PieceType.rocketH;
    return null;
  }

  /// Plays a tap. Returns null (and changes nothing) when it is not a move.
  MoveResult? tap(Cell x) {
    final p = at(x);
    if (p == null) return null;
    final res = MoveResult();
    if (p.isPower) {
      _tapPower(x, res);
    } else {
      final g = groupAt(x);
      if (g.length < 2) return null;
      _blastGroup(x, g, p.color, res);
    }
    _settle(res);
    return res;
  }

  void _blastGroup(Cell x, Set<Cell> g, int color, MoveResult res) {
    final power = powerFor(g.length, vertical: _rng.nextBool());
    for (final cell in g) {
      res.add(Fx(power == null ? FxType.pop : FxType.merge, cell, 0, color: color, id: at(cell)!.id));
      res.clear(GoalType.values[color]);
      cells[cell.r][cell.c] = null;
    }
    res.score += 10 * g.length * g.length;
    final touched = {for (final cell in g) ...around(cell)}..removeAll(g);
    for (final cell in touched) {
      _hit(cell, 0, res, matchColor: color);
    }
    if (power != null) {
      final made = _new(power, color: color);
      cells[x.r][x.c] = made;
      res.add(Fx(FxType.create, x, 0.16, color: color, id: made.id, piece: made.copy()));
    }
  }

  void _tapPower(Cell x, MoveResult res) {
    final cluster = _flood(x, (q) => q.isPower);
    if (cluster.length == 1) {
      _detonate(x, 0, res);
      return;
    }
    // Neighbouring power-ups combine into one stronger blast at the tap.
    final types = [for (final y in cluster) at(y)!.type];
    for (final y in cluster) {
      res.add(Fx(FxType.merge, y, 0, id: at(y)!.id, color: at(y)!.color));
      cells[y.r][y.c] = null;
    }
    final rainbows = types.where((t) => t == PieceType.rainbow).length;
    final bombs = types.where((t) => t == PieceType.bomb).length;
    const t = 0.16;
    if (rainbows >= 2) {
      res.add(Fx(FxType.rainbow, x, t));
      for (final y in allCells) {
        _hit(y, t + 0.04 * _dist(x, y), res);
      }
    } else if (rainbows == 1) {
      // Turn the most common colour into copies of the partner, then fire them.
      final color = _commonColor();
      res.add(Fx(FxType.rainbow, x, t, color: color));
      final targets = [
        for (final y in allCells)
          if ((at(y)?.isFreeCube ?? false) && at(y)!.color == color) y,
      ];
      for (final y in targets) {
        final old = at(y)!;
        res.add(Fx(FxType.pop, y, t, color: color, id: old.id));
        res.clear(GoalType.values[color]);
        res.score += 50;
        cells[y.r][y.c] = _new(
          bombs > 0 ? PieceType.bomb : (_rng.nextBool() ? PieceType.rocketH : PieceType.rocketV),
          color: color,
        );
        res.add(Fx(FxType.create, y, t, color: color, id: at(y)!.id, piece: at(y)!.copy()));
      }
      for (var i = 0; i < targets.length; i++) {
        _detonate(targets[i], t + 0.25 + i * 0.05, res);
      }
    } else if (bombs >= 2) {
      _bomb(x, t, res, radius: 3);
    } else if (bombs == 1) {
      for (var d = -1; d <= 1; d++) {
        _line(x, d, true, t, res);
        _line(x, d, false, t, res);
      }
    } else {
      _line(x, 0, true, t, res);
      _line(x, 0, false, t, res);
    }
  }

  static int _dist(Cell a, Cell b) => max((a.r - b.r).abs(), (a.c - b.c).abs());

  int _commonColor() {
    final n = List.filled(6, 0);
    for (final y in allCells) {
      final p = at(y);
      if (p != null && p.isFreeCube) n[p.color]++;
    }
    return n.indexOf(n.reduce(max));
  }

  void _line(Cell x, int offset, bool horizontal, double t, MoveResult res) {
    final from = horizontal ? (r: x.r + offset, c: x.c) : (r: x.r, c: x.c + offset);
    if (!inside(from)) return;
    res.add(Fx(horizontal ? FxType.rocketH : FxType.rocketV, from, t));
    for (var i = 0; i < (horizontal ? cols : rows); i++) {
      final y = horizontal ? (r: from.r, c: i) : (r: i, c: from.c);
      _hit(y, t + 0.035 * _dist(from, y), res);
    }
  }

  void _bomb(Cell x, double t, MoveResult res, {int radius = 2}) {
    res.add(Fx(radius > 2 ? FxType.bigBomb : FxType.bomb, x, t));
    for (final y in allCells) {
      final dr = (x.r - y.r).abs(), dc = (x.c - y.c).abs();
      // Rounded blast: the far corners survive.
      if (dr <= radius && dc <= radius && dr + dc < radius * 2) {
        _hit(y, t + 0.04 * _dist(x, y), res);
      }
    }
  }

  void _clearColor(Cell x, int color, double t, MoveResult res) {
    res.add(Fx(FxType.rainbow, x, t, color: color));
    for (final y in allCells) {
      final p = at(y);
      if (p?.type == PieceType.cube && p!.color == color) _hit(y, t + 0.15 + 0.03 * _dist(x, y), res);
    }
  }

  void _detonate(Cell x, double t, MoveResult res) {
    final p = at(x);
    if (p == null || !p.isPower) return; // already set off by a neighbour
    cells[x.r][x.c] = null;
    res.add(Fx(FxType.pop, x, t, id: p.id, color: p.color));
    res.score += 50;
    switch (p.type) {
      case PieceType.rocketH:
        _line(x, 0, true, t, res);
      case PieceType.rocketV:
        _line(x, 0, false, t, res);
      case PieceType.bomb:
        _bomb(x, t, res);
      default:
        _clearColor(x, p.color, t, res);
    }
  }

  /// One hit on a cell. [matchColor] is set when it comes from a cube group
  /// blasted next door, null when it comes from a power-up or booster.
  void _hit(Cell x, double t, MoveResult res, {int? matchColor}) {
    final p = at(x);
    if (p == null) return;
    final byPower = matchColor == null;
    void fx(FxType type) => res.add(Fx(type, x, t, color: p.color, id: p.id));

    if (p.ice > 0) {
      p.ice--;
      fx(p.ice == 0 ? FxType.iceBreak : FxType.iceHit);
      res.score += 50;
      if (p.ice == 0) res.clear(GoalType.ice);
      return;
    }
    if (p.locked) {
      if (!byPower && matchColor != p.color) return;
      p.locked = false;
      fx(FxType.unlock);
      res.score += 100;
      res.clear(GoalType.lock);
      return;
    }
    switch (p.type) {
      case PieceType.cube:
        if (!byPower) return;
        cells[x.r][x.c] = null;
        fx(FxType.pop);
        res.score += 50;
        res.clear(GoalType.values[p.color]);
      case PieceType.wood:
        p.hp--;
        res.score += 50;
        fx(p.hp == 0 ? FxType.woodBreak : FxType.woodHit);
        if (p.hp == 0) {
          cells[x.r][x.c] = null;
          res.clear(GoalType.wood);
        }
      case PieceType.stone:
        if (!byPower) return;
        cells[x.r][x.c] = null;
        fx(FxType.stoneBreak);
        res.score += 150;
        res.clear(GoalType.stone);
      case PieceType.acorn:
        return;
      default:
        if (byPower) _detonate(x, t, res);
    }
  }

  // ---- Boosters (from the player's inventory; they never cost a move) ----

  /// Whether a hammer blow at [x] would do anything.
  bool canHammer(Cell x) => at(x) != null && at(x)!.type != PieceType.acorn;

  MoveResult? hammer(Cell x) {
    if (!canHammer(x)) return null;
    final res = MoveResult()..add(Fx(FxType.hammer, x, 0));
    final p = at(x)!;
    // The hammer smashes the whole thing, however many layers it has.
    while (identical(at(x), p)) {
      _hit(x, 0.3, res);
    }
    _settle(res);
    return res;
  }

  MoveResult? rocketBooster(Cell x) {
    if (!inside(x) || hole[x.r][x.c]) return null;
    final res = MoveResult();
    _line(x, 0, true, 0, res);
    _line(x, 0, false, 0, res);
    _settle(res);
    return res;
  }

  MoveResult? bombBooster(Cell x) {
    if (!inside(x) || hole[x.r][x.c]) return null;
    final res = MoveResult();
    _bomb(x, 0, res);
    _settle(res);
    return res;
  }

  MoveResult? rainbowBooster(Cell x) {
    final p = at(x);
    if (p == null || p.type != PieceType.cube) return null;
    final res = MoveResult();
    _clearColor(x, p.color, 0, res);
    _settle(res);
    return res;
  }

  /// Victory lap: each unused move becomes a rocket and fires.
  MoveResult finale(int movesLeft) {
    final res = MoveResult()..score += 300 * movesLeft;
    final cubes = [
      for (final x in allCells)
        if (at(x)?.isFreeCube ?? false) x,
    ]..shuffle(_rng);
    final picks = cubes.take(min(movesLeft, 12)).toList();
    for (final x in picks) {
      final old = at(x)!;
      res.add(Fx(FxType.pop, x, 0, color: old.color, id: old.id));
      cells[x.r][x.c] = _new(_rng.nextBool() ? PieceType.rocketH : PieceType.rocketV, color: old.color);
      res.add(Fx(FxType.create, x, 0, color: old.color, id: at(x)!.id, piece: at(x)!.copy()));
    }
    for (var i = 0; i < picks.length; i++) {
      _detonate(picks[i], 0.2 + i * 0.1, res);
    }
    _settle(res);
    return res;
  }

  // ---- After a blast ----

  void _settle(MoveResult res) {
    var again = true;
    while (again) {
      _gravity();
      again = false;
      for (var c = 0; c < cols; c++) {
        final r = _floor(c);
        if (r < 0 || cells[r][c]?.type != PieceType.acorn) continue;
        res.fx.add(Fx(FxType.acorn, (r: r, c: c), res.settleAt + 0.35, id: cells[r][c]!.id));
        res.clear(GoalType.acorn);
        res.score += 500;
        cells[r][c] = null;
        again = true;
      }
    }
    res.shuffled = _ensureMove();
  }

  /// Lowest playable row in a column, or -1.
  int _floor(int c) {
    for (var r = rows - 1; r >= 0; r--) {
      if (!hole[r][c]) return r;
    }
    return -1;
  }

  /// Drops loose pieces and refills every column that is open to the top.
  void _gravity() {
    for (var c = 0; c < cols; c++) {
      var w = rows - 1; // next cell to fill
      for (var r = rows - 1; r >= 0; r--) {
        if (hole[r][c]) continue;
        final p = cells[r][c];
        if (p == null) continue;
        if (p.isStatic) {
          w = r - 1;
          continue;
        }
        while (hole[w][c]) {
          w--;
        }
        if (w != r) {
          cells[w][c] = p;
          cells[r][c] = null;
        }
        w--;
      }
      for (; w >= 0; w--) {
        if (!hole[w][c]) cells[w][c] ??= _cube();
      }
    }
  }

  bool get hasMove => groups().isNotEmpty || allCells.any((x) => at(x)?.isPower ?? false);

  /// Recolours free cubes when no move is left, so play can never dead-end.
  bool _ensureMove() {
    if (hasMove) return false;
    final free = [
      for (final x in allCells)
        if (at(x)?.isFreeCube ?? false) x,
    ];
    for (var i = 0; i < 20; i++) {
      for (final x in free) {
        at(x)!.color = _anyColor();
      }
      if (hasMove) return true;
    }
    // Too few loose cubes to pair up: hand out a rocket instead.
    final loose = free.isNotEmpty
        ? free
        : [
            for (final x in allCells)
              if (!hole[x.r][x.c] && at(x)?.type != PieceType.acorn) x,
          ];
    if (loose.isEmpty) return false;
    final x = loose[_rng.nextInt(loose.length)];
    cells[x.r][x.c] = _new(PieceType.rocketH);
    return true;
  }
}

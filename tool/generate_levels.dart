// Builds and balances the 100 levels in assets/levels/levels.json.
//   dart run tool/generate_levels.dart
// Each layout is played by the bot many times; its results set the move limit
// and star scores. To add levels, raise [count] or append to the JSON by hand.
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:poppy_blast_adventure/game/game_session.dart';
import 'package:poppy_blast_adventure/models/level.dart';

import 'bot.dart';

const count = 100;
const trials = 24;
const workers = 7;
const cap = 70;

typedef Shape = bool Function(int r, int c, int rows, int cols);

int mirror(int c, int cols) => min(c, cols - 1 - c);

/// Holes cut out of the board.
final List<Shape> masks = [
  (r, c, h, w) => false,
  (r, c, h, w) => mirror(c, w) + (h - 1 - r) < 2, // bottom corners
  (r, c, h, w) => mirror(c, w) + min(r, h - 1 - r) < 1, // four corners
  (r, c, h, w) => c == w ~/ 2 && r >= h - 2, // notch
  (r, c, h, w) => mirror(c, w) == 0 && r >= 3 && r <= 5, // waist
  (r, c, h, w) => mirror(c, w) + r < 2, // rounded top
  (r, c, h, w) => (r == 5) && mirror(c, w) == 2, // two windows
  (r, c, h, w) => mirror(c, w) + (h - 1 - r) < 3, // bowl
  (r, c, h, w) => r == 5 && c == w ~/ 2, // keyhole
  (r, c, h, w) => mirror(c, w) == 0 && r >= h - 4, // goblet
];

/// Where obstacles go. The top three rows always stay clear.
final List<Shape> patterns = [
  (r, c, h, w) => r == h - 1,
  (r, c, h, w) => r >= h - 4 && mirror(c, w) == 1,
  (r, c, h, w) => r >= h - 3 && (r + c).isEven,
  (r, c, h, w) => (r == 4 || r == h - 2) && mirror(c, w) >= 2,
  (r, c, h, w) => mirror(c, w) == r - 4,
  (r, c, h, w) => (r - 6).abs() + (c - w ~/ 2).abs() == 2,
  (r, c, h, w) => r >= 4 && c == w ~/ 2 || r == 6 && mirror(c, w) >= 2,
  (r, c, h, w) => r >= 5 && mirror(c, w) == 3,
  (r, c, h, w) => r >= 4 && mirror(c, w) == 0,
  (r, c, h, w) => r == 5 && c.isEven || r == 7 && c.isOdd,
  (r, c, h, w) => r >= h - 2 && mirror(c, w) >= 2,
  (r, c, h, w) => r >= 4 && r.isEven && mirror(c, w).isEven,
  (r, c, h, w) => mirror(c, w) == h - 1 - r,
  (r, c, h, w) => r >= 4 && r <= 7 && (mirror(c, w) == 2 || ((r == 4 || r == 7) && mirror(c, w) > 2)),
];

Level build(int id, int attempt) {
  final rng = Random(id * 1000 + attempt);
  // Twelve tries per idea, each a little easier, before changing obstacles.
  final idea = attempt ~/ 12;
  final ease = 1 - (attempt % 12) * 0.06;
  final hard = id % 10 == 0;
  final (cols, rows) = id == 1
      ? (9, 10)
      : [(9, 10), (9, 9), (8, 9), (9, 10), (7, 10), (8, 10), (9, 10), (7, 9)][id % 8];
  final palette = [0, 1, 2, 3, 4, 5]..shuffle(rng);
  palette.length = id <= 12 || id % 10 == 1 ? 4 : 5;
  if (id == 1) palette.setAll(0, [0, 1, 2, 3]);

  // Obstacle kinds arrive one at a time.
  final pool = [
    'w',
    if (id >= 6) 'a',
    if (id >= 11) 'i',
    if (id >= 16) 'W',
    if (id >= 21) 'l',
    if (id >= 31) 's',
    if (id >= 41) 'I',
  ];
  const debut = {1: 'w', 6: 'a', 11: 'i', 16: 'W', 21: 'l', 31: 's', 41: 'I'};
  final main = debut[id] ?? pool[(id + idea) % pool.length];
  final second = id < 8 ? main : pool[(id + id ~/ pool.length + 2 + idea) % pool.length];

  final mask = id == 1 ? masks[0] : masks[(id * 3 + idea) % masks.length];
  final p1 = patterns[(id * 5 + attempt) % patterns.length];
  final p2 = patterns[(id * 9 + 4 + attempt) % patterns.length];
  final density = min(1.0, 0.55 + id * 0.006);

  final g = [
    for (var r = 0; r < rows; r++) [for (var c = 0; c < cols; c++) mask(r, c, rows, cols) ? '#' : '.'],
  ];
  void put(int r, int c, String ch) {
    if (g[r][c] == '.') g[r][c] = ch;
  }

  // Mirrored placement keeps the layouts tidy.
  void stamp(Shape p, String ch, int limit) {
    if (ch == 'a') return;
    var n = 0;
    for (var r = rows - 1; r >= 3; r--) {
      for (var c = 0; c < (cols + 1) ~/ 2; c++) {
        if (!p(r, c, rows, cols) || n >= limit || rng.nextDouble() > density) continue;
        put(r, c, ch);
        put(r, cols - 1 - c, ch);
        n += 2;
      }
    }
  }

  stamp(p1, main, ((main == 's' ? 6 : (id < 6 ? 6 : 16)) * ease).round());
  if (second != main) stamp(p2, second, ((second == 's' ? 4 : 12) * ease).round());
  if (main == 'a' || second == 'a') {
    final n = max(1, ((id < 20 ? 2 : (id < 60 ? 3 : 4)) * ease).round());
    final columns = [for (var c = 0; c < cols; c++) c]..shuffle(rng);
    for (final c in columns.take(n)) {
      put(g[0][c] == '#' ? 2 : id % 2, c, 'a');
    }
  }
  // Every level has at least one obstacle.
  if (!g.any((row) => row.any('wWiIls'.contains))) {
    put(rows - 1, cols ~/ 2 - 1, 'w');
    put(rows - 1, cols ~/ 2 + 1, 'w');
    put(rows - 2, 1, 'w');
    put(rows - 2, cols - 2, 'w');
  }

  int n(String chars) => g.fold(0, (a, row) => a + row.where(chars.contains).length);
  final goals = <GoalType, int>{};
  void obstacle(GoalType t, String chars) {
    if (n(chars) > 0) goals[t] = n(chars);
  }

  obstacle(GoalType.acorn, 'a');
  obstacle(GoalType.wood, 'wW');
  obstacle(GoalType.ice, 'iI');
  obstacle(GoalType.lock, 'l');
  obstacle(GoalType.stone, 's');
  final tough = {GoalType.acorn, GoalType.stone, GoalType.lock}.where(goals.containsKey).length;
  final want = goals.length >= 3 || tough > 0 || id == 1 ? 1 : 2;
  final base = 10 + id ~/ 9 + (hard ? 4 : 0);
  if (id % 9 == 5) {
    goals[GoalType.score] = 3000 + id * 60 + 20 * rng.nextInt(10);
  } else {
    for (final c in palette.take(want)) {
      goals[GoalType.values[c]] = max(8, ((base + rng.nextInt(8)) * ease).round());
    }
  }
  return Level(
    id: id,
    moves: cap,
    palette: palette,
    goals: goals,
    grid: [for (final row in g) row.join()],
    star2: 1,
    star3: 2,
  );
}

Level withMoves(Level l, int moves, int s2, int s3) =>
    Level(id: l.id, moves: moves, palette: l.palette, goals: l.goals, grid: l.grid, star2: s2, star3: s3);

/// Share of bot attempts that should beat the limit: generous early on,
/// tightening with progress, with a harder level every tenth.
double targetRate(int id) => (0.95 - id * 0.004 - (id % 10 == 0 ? 0.08 : 0)).clamp(0.5, 0.95);

int maxMoves(int id) => id <= 10 ? 28 : 40;

Level? design(int id) {
  for (var attempt = 0; attempt < 120; attempt++) {
    final draft = build(id, attempt);
    final used = <int>[];
    for (var t = 0; t < trials; t++) {
      final s = play(draft, 5000 + t);
      used.add(s.status == GameStatus.won ? cap - s.movesLeft : 999);
      if (used.where((u) => u == 999).length > trials * (1 - targetRate(id))) break;
      if (t == 7 && used.where((u) => u > maxMoves(id)).length > 4) break;
    }
    used.sort();
    if (used.length < trials) continue;
    final moves = used[((trials - 1) * targetRate(id)).round()] + (id <= 5 ? 5 : 1);
    if (moves < (id <= 10 ? 8 : 14) || moves > maxMoves(id)) continue;

    final scores = <int>[];
    for (var t = 0; t < trials; t++) {
      final s = play(withMoves(draft, moves, 1, 2), 9000 + t);
      if (s.status != GameStatus.won) continue;
      s.finale();
      scores.add(s.score);
    }
    if (scores.length < trials * 0.35) continue;
    scores.sort();
    int at(double q) => (scores[((scores.length - 1) * q).round()] / 100).round() * 100;
    final s2 = at(0.3);
    return withMoves(draft, moves, s2, max(s2 + 300, at(0.7)));
  }
  return null;
}

/// With no arguments, builds every level missing from the file. Level numbers
/// as arguments rebuild just those.
Future<void> main(List<String> args) async {
  final watch = Stopwatch()..start();
  final file = File('assets/levels/levels.json');
  final levels = {
    if (file.existsSync())
      for (final l in Level.parseAll(file.readAsStringSync())) l.id: l,
  };
  final todo = args.isNotEmpty
      ? args.map(int.parse).toList()
      : [
          for (var id = 1; id <= count; id++)
            if (!levels.containsKey(id)) id,
        ];
  final failed = <int>[];

  void save() {
    final sorted = levels.values.toList()..sort((a, b) => a.id - b.id);
    file.writeAsStringSync('[\n${sorted.map((l) => jsonEncode(l.toJson())).join(',\n')}\n]\n');
  }

  Future<void> worker() async {
    while (todo.isNotEmpty) {
      final id = todo.removeAt(0);
      final level = await Isolate.run(() => design(id));
      if (level == null) {
        failed.add(id);
        continue;
      }
      levels[id] = level;
      save();
      stdout.writeln(
        '$id: ${level.cols}x${level.rows} colours ${level.palette.length} moves ${level.moves} '
        '${level.goals.entries.map((e) => '${e.key.name} ${e.value}').join(', ')} | ${level.star2}/${level.star3}',
      );
    }
  }

  await Future.wait([for (var w = 0; w < workers; w++) worker()]);
  stdout.writeln('Done in ${watch.elapsed.inSeconds}s. No layout found for: $failed');
}

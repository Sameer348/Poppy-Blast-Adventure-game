import 'dart:convert';

/// What a level can ask for. The first six are cube colours, in colour order.
enum GoalType {
  red,
  blue,
  green,
  yellow,
  purple,
  orange,
  wood,
  ice,
  lock,
  stone,
  acorn,
  score;

  bool get isColor => index < 6;
}

/// One level, as stored in assets/levels/levels.json.
///
/// Grid characters: `.` cube, `#` hole, `w`/`W` crate (1/2 hits),
/// `i`/`I` frozen cube (1/2 layers), `l` chained cube, `s` stone, `a` acorn.
class Level {
  Level({
    required this.id,
    required this.moves,
    required this.palette,
    required this.goals,
    required this.grid,
    required this.star2,
    required this.star3,
  });

  factory Level.fromJson(Map<String, dynamic> j) {
    final level = Level(
      id: j['id'] as int,
      moves: j['moves'] as int,
      palette: (j['palette'] as List).cast<int>(),
      goals: {
        for (final e in (j['goals'] as Map<String, dynamic>).entries) GoalType.values.byName(e.key): e.value as int,
      },
      grid: (j['grid'] as List).cast<String>(),
      star2: j['star2'] as int,
      star3: j['star3'] as int,
    );
    if (level.grid.isEmpty ||
        level.grid.any((r) => r.length != level.cols) ||
        level.goals.isEmpty ||
        level.moves < 1 ||
        level.palette.toSet().length < 3 ||
        level.palette.any((c) => c < 0 || c > 5)) {
      throw FormatException('Level ${level.id} is malformed');
    }
    return level;
  }

  final int id;
  final int moves;

  /// Which cube colours appear.
  final List<int> palette;
  final Map<GoalType, int> goals;
  final List<String> grid;

  /// Scores needed for two and three stars. Any win earns one.
  final int star2;
  final int star3;

  int get rows => grid.length;
  int get cols => grid.first.length;

  /// Themed area of the map, 20 levels each.
  int get world => worldOf(id);
  static int worldOf(int id) => ((id - 1) ~/ 20) % 5;

  int starsFor(int score) => score >= star3 ? 3 : (score >= star2 ? 2 : 1);

  Map<String, dynamic> toJson() => {
    'id': id,
    'moves': moves,
    'palette': palette,
    'goals': {for (final e in goals.entries) e.key.name: e.value},
    'star2': star2,
    'star3': star3,
    'grid': grid,
  };

  static List<Level> parseAll(String json) => [
    for (final l in jsonDecode(json) as List) Level.fromJson(l as Map<String, dynamic>),
  ];
}

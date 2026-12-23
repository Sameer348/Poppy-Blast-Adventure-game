import 'package:flutter_test/flutter_test.dart';
import 'package:poppy_blast_adventure/game/board.dart';
import 'package:poppy_blast_adventure/game/game_session.dart';
import 'package:poppy_blast_adventure/models/booster.dart';
import 'package:poppy_blast_adventure/models/level.dart';
import 'package:poppy_blast_adventure/models/piece.dart';

Level level(List<String> grid, {Map<GoalType, int>? goals, int moves = 10}) => Level(
  id: 1,
  moves: moves,
  palette: const [0, 1, 2, 3, 4, 5],
  goals: goals ?? {GoalType.red: 999},
  grid: grid,
  star2: 1000,
  star3: 2000,
);

/// Paints cube colours by digit; other characters leave the cell alone.
void paint(Board b, List<String> colors) {
  for (var r = 0; r < b.rows; r++) {
    for (var c = 0; c < b.cols; c++) {
      final n = int.tryParse(colors[r][c]);
      if (n != null) b.cells[r][c]!.color = n;
    }
  }
}

Board board(List<String> grid, List<String> colors) => Board(level(grid), 1)..replaceColors(colors);

extension on Board {
  void replaceColors(List<String> colors) => paint(this, colors);
  Piece put(int r, int c, PieceType t, {int color = 0}) => cells[r][c] = Piece(9000 + r * 10 + c, t, color: color);
}

/// 5x5 with no two equal neighbours.
const quiet = ['01234', '23401', '40123', '12340', '34012'];
const open5 = ['.....', '.....', '.....', '.....', '.....'];

void main() {
  group('matching', () {
    test('finds orthogonal groups only', () {
      final b = board(['...', '...', '...'], ['001', '102', '020']);
      expect(b.groupAt((r: 0, c: 0)), {(r: 0, c: 0), (r: 0, c: 1), (r: 1, c: 1)});
      expect(b.groupAt((r: 2, c: 0)), {(r: 2, c: 0)});
    });

    test('a single cube, a hole and an outside cell are not moves', () {
      final b = board(['..#', '...'], ['01x', '230']);
      expect(b.tap((r: 0, c: 0)), isNull);
      expect(b.tap((r: 0, c: 2)), isNull);
      expect(b.tap((r: -1, c: 9)), isNull);
    });

    test('frozen and chained cubes do not join groups', () {
      final b = board(['.i.', '.l.'], ['000', '000']);
      expect(b.groupAt((r: 0, c: 0)).length, 2);
      expect(b.groupAt((r: 0, c: 1)), isEmpty);
    });

    test('score grows with the square of the group', () {
      final b = board(open5, ['00234', '23401', '40123', '12340', '34012']);
      expect(b.tap((r: 0, c: 0))!.score, 40);
    });
  });

  group('gravity', () {
    test('pieces fall straight down, keep identity, and the board refills', () {
      final b = board(open5, ['01234', '23401', '40123', '12340', '32012']);
      b.cells[3][1]!.color = 4;
      b.cells[4][1]!.color = 4;
      final above = b.cells[2][1]!.id;
      b.tap((r: 4, c: 1));
      expect(b.cells[4][1]!.id, above);
      expect(b.cells.expand((r) => r).every((p) => p != null), isTrue);
    });

    test('pieces pass through holes', () {
      final b = board(['..', '..', '#.', '..', '..'], ['01', '23', 'x4', '05', '01']);
      final id = b.cells[1][0]!.id;
      b.tap((r: 4, c: 0));
      expect(b.cells[4][0]!.id, id);
    });

    test('nothing falls past a crate, and the space under it stays empty', () {
      final b = board(['...', 'Ws.', '...', '...'], ['012', 'xx3', '414', '452']);
      final crate = b.cells[1][0]!.id;
      b.tap((r: 3, c: 0));
      expect(b.cells[1][0]!.id, crate);
      expect(b.cells[2][0], isNull);
      expect(b.cells[3][0], isNull);
    });
  });

  group('power-ups', () {
    test('made at group sizes 5, 7 and 9', () {
      expect(Board.powerFor(4), isNull);
      expect(Board.powerFor(5), PieceType.rocketH);
      expect(Board.powerFor(6, vertical: true), PieceType.rocketV);
      expect(Board.powerFor(7), PieceType.bomb);
      expect(Board.powerFor(8), PieceType.bomb);
      expect(Board.powerFor(9), PieceType.rainbow);
    });

    test('a group of five leaves a rocket at the tapped cell', () {
      final b = board(open5, ['01234', '23401', '40123', '12340', '55555']);
      final res = b.tap((r: 4, c: 2))!;
      expect(b.cells[4][2]!.type, anyOf(PieceType.rocketH, PieceType.rocketV));
      expect(res.cleared[GoalType.orange], 5);
    });

    test('rocket clears its row only', () {
      final b = board(open5, quiet)..put(2, 2, PieceType.rocketH);
      final res = b.tap((r: 2, c: 2))!;
      expect(res.cleared.values.fold(0, (a, n) => a + n), 4);
      expect(res.fx.where((f) => f.type == FxType.pop).every((f) => f.cell.r == 2), isTrue);
    });

    test('bomb clears a rounded 5x5', () {
      final b = board(open5, quiet)..put(2, 2, PieceType.bomb);
      final res = b.tap((r: 2, c: 2))!;
      expect(res.cleared.values.fold(0, (a, n) => a + n), 20); // 25 - 4 corners - itself
    });

    test('rainbow clears every cube of its colour', () {
      final b = board(open5, quiet);
      final n = b.allCells.where((x) => b.at(x)!.color == 3 && x != (r: 0, c: 0)).length;
      b.put(0, 0, PieceType.rainbow, color: 3);
      final res = b.tap((r: 0, c: 0))!;
      expect(res.cleared, {GoalType.yellow: n});
    });

    test('blasts chain into other power-ups', () {
      final b = board(open5, quiet)
        ..put(2, 0, PieceType.rocketH)
        ..put(2, 4, PieceType.rocketV);
      final res = b.tap((r: 2, c: 0))!;
      expect(res.fx.where((f) => f.type == FxType.rocketV), hasLength(1));
      expect(res.cleared.values.fold(0, (a, n) => a + n), 7); // 3 in the row + 4 in the column
    });

    test('two neighbouring rainbows clear the board', () {
      final b = board(open5, quiet)
        ..put(2, 2, PieceType.rainbow)
        ..put(2, 3, PieceType.rainbow);
      expect(b.tap((r: 2, c: 2))!.cleared.values.fold(0, (a, n) => a + n), 23);
    });

    test('rainbow plus bomb terminates and leaves a full board', () {
      final b = board(open5, quiet)
        ..put(2, 2, PieceType.rainbow)
        ..put(2, 3, PieceType.bomb);
      b.tap((r: 2, c: 2));
      expect(b.cells.expand((r) => r).every((p) => p != null), isTrue);
    });
  });

  group('obstacles', () {
    test('crate breaks next to a match; a double crate needs two', () {
      final b = board(['...', 'wW.', '...'], ['001', 'xx2', '345']);
      final res = b.tap((r: 0, c: 0))!;
      expect(res.cleared[GoalType.wood], 1);
      expect(b.cells[1][1]!.hp, 1);
    });

    test('ice frees the cube instead of removing it', () {
      final b = board(['..', 'i.', '..'], ['00', '12', '34']);
      final id = b.cells[1][0]!.id;
      final res = b.tap((r: 0, c: 0))!;
      expect(res.cleared[GoalType.ice], 1);
      expect(b.cells[1][0]!.id, id);
      expect(b.cells[1][0]!.isFreeCube, isTrue);
    });

    test('chain opens only for its own colour', () {
      final b = board(['..', 'l.', '..'], ['00', '12', '34']);
      expect(b.tap((r: 0, c: 0))!.cleared[GoalType.lock], isNull);
      final b2 = board(['..', 'l.', '..'], ['00', '02', '34']);
      expect(b2.tap((r: 0, c: 0))!.cleared[GoalType.lock], 1);
    });

    test('stone ignores matches but breaks to a rocket', () {
      final b = board(['...', 's..', '...'], ['001', 'x23', '451']);
      expect(b.tap((r: 0, c: 0))!.cleared[GoalType.stone], isNull);
      b.put(1, 2, PieceType.rocketH);
      expect(b.tap((r: 1, c: 2))!.cleared[GoalType.stone], 1);
    });

    test('acorn survives blasts and is collected at the bottom', () {
      final b = board(['a..', '...', '...'], ['x12', '034', '051']);
      final res = b.tap((r: 1, c: 0))!;
      expect(res.cleared[GoalType.acorn], 1);
      expect(b.cells.expand((r) => r).any((p) => p?.type == PieceType.acorn), isFalse);
    });
  });

  group('no dead ends', () {
    test('a board with no pairs reshuffles itself', () {
      for (var seed = 0; seed < 300; seed++) {
        expect(Board(level(['...', '...']), seed).hasMove, isTrue);
      }
    });
    test('even when no cube is loose', () {
      expect(Board(level(['ii', 'ss']), 1).hasMove, isTrue);
    });
  });

  group('session', () {
    GameSession session({Map<GoalType, int>? goals, int moves = 2}) =>
        GameSession(level(open5, goals: goals, moves: moves), seed: 1);

    void pair(GameSession s) => paint(s.board, ['00234', '23401', '40123', '12340', '34012']);

    test('only real moves are counted', () {
      final s = session();
      paint(s.board, quiet);
      s.tap((r: 0, c: 0));
      expect(s.movesLeft, 2);
      pair(s);
      s.tap((r: 0, c: 0));
      expect(s.movesLeft, 1);
      expect(s.score, 40);
    });

    test('winning on the last move is a win', () {
      final s = session(goals: {GoalType.red: 2}, moves: 1);
      pair(s);
      s.tap((r: 0, c: 0));
      expect(s.status, GameStatus.won);
      expect(s.finale(), isNull);
      expect(s.tap((r: 0, c: 0)), isNull);
    });

    test('running out of moves loses; extra moves resume play', () {
      final s = session(moves: 1);
      pair(s);
      s.tap((r: 0, c: 0));
      expect(s.status, GameStatus.lost);
      s.addMoves(5);
      expect(s.status, GameStatus.playing);
      expect(s.movesLeft, 5);
    });

    test('score objective completes', () {
      final s = session(goals: {GoalType.score: 40});
      pair(s);
      s.tap((r: 0, c: 0));
      expect(s.status, GameStatus.won);
    });

    test('unused moves become a bonus', () {
      final s = session(goals: {GoalType.red: 2}, moves: 6);
      pair(s);
      s.tap((r: 0, c: 0));
      final before = s.score;
      expect(s.finale(), isNotNull);
      expect(s.score, greaterThanOrEqualTo(before + 5 * 300));
      expect(s.movesLeft, 0);
    });

    test('boosters act without costing a move', () {
      for (final b in BoosterType.values) {
        final s = session();
        paint(s.board, quiet);
        final res = s.useBooster(b, (r: 2, c: 2))!;
        final n = res.cleared.values.fold(0, (a, n) => a + n);
        expect(n, switch (b) {
          BoosterType.hammer => 1,
          BoosterType.rocket => 9,
          BoosterType.bomb => 21,
          BoosterType.rainbow => 5,
        }, reason: b.name);
        expect(s.movesLeft, 2);
      }
    });

    test('hammer smashes every layer; boosters reject useless targets', () {
      final s = GameSession(level(['...', 'IW#', 'a..', '...']), seed: 1);
      expect(s.useBooster(BoosterType.hammer, (r: 1, c: 0))!.cleared[GoalType.ice], 1);
      expect(s.useBooster(BoosterType.hammer, (r: 1, c: 1))!.cleared[GoalType.wood], 1);
      expect(s.useBooster(BoosterType.bomb, (r: 1, c: 2)), isNull);
      expect(s.useBooster(BoosterType.rainbow, (r: 9, c: 9)), isNull);
    });
  });
}

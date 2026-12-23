import '../models/booster.dart';
import '../models/level.dart';
import 'board.dart';

enum GameStatus { playing, won, lost }

/// One attempt at a level: board, moves, score and objectives.
class GameSession {
  GameSession(this.level, {required int seed})
    : board = Board(level, seed),
      movesLeft = level.moves,
      remaining = Map.of(level.goals);

  final Level level;
  final Board board;
  int movesLeft;
  int score = 0;

  /// What is still needed for each objective.
  final Map<GoalType, int> remaining;
  GameStatus status = GameStatus.playing;

  bool get _done => remaining.values.every((n) => n <= 0);
  int get stars => level.starsFor(score);

  /// Star progress for the score bar, 0-1 at three stars.
  double get starProgress => (score / level.star3).clamp(0.0, 1.0);

  MoveResult? tap(Cell x) {
    if (status != GameStatus.playing) return null;
    final res = board.tap(x);
    if (res == null) return null;
    movesLeft--;
    _apply(res);
    return res;
  }

  MoveResult? useBooster(BoosterType b, Cell x) {
    if (status != GameStatus.playing) return null;
    final res = switch (b) {
      BoosterType.hammer => board.hammer(x),
      BoosterType.rocket => board.rocketBooster(x),
      BoosterType.bomb => board.bombBooster(x),
      BoosterType.rainbow => board.rainbowBooster(x),
    };
    if (res != null) _apply(res);
    return res;
  }

  void _apply(MoveResult res) {
    score += res.score;
    for (final e in res.cleared.entries) {
      final left = remaining[e.key];
      if (left != null) remaining[e.key] = left > e.value ? left - e.value : 0;
    }
    final target = level.goals[GoalType.score];
    if (target != null) remaining[GoalType.score] = score >= target ? 0 : target - score;
    if (_done) {
      status = GameStatus.won;
    } else if (movesLeft == 0) {
      status = GameStatus.lost;
    }
  }

  /// Turns unused moves into bonus rockets after a win. Null when none remain.
  MoveResult? finale() {
    if (status != GameStatus.won || movesLeft == 0) return null;
    final res = board.finale(movesLeft);
    score += res.score;
    movesLeft = 0;
    return res;
  }

  /// Carries on after running out of moves.
  void addMoves(int n) {
    if (status != GameStatus.lost) return;
    movesLeft += n;
    status = GameStatus.playing;
  }
}

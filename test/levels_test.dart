import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:poppy_blast_adventure/game/game_session.dart';
import 'package:poppy_blast_adventure/models/level.dart';

import '../tool/bot.dart';

void main() {
  final levels = Level.parseAll(File('assets/levels/levels.json').readAsStringSync());

  test('there are 100 levels, numbered in order', () {
    expect([for (final l in levels) l.id], [for (var i = 1; i <= 100; i++) i]);
  });

  test('layouts and objectives are all different', () {
    expect({for (final l in levels) l.grid.join('/')}, hasLength(100));
    expect({for (final l in levels) l.goals.toString()}, hasLength(100));
  });

  test('every level has an obstacle, and goals match what is on the board', () {
    for (final l in levels) {
      final all = l.grid.join();
      int n(String chars) => all.split('').where(chars.contains).length;
      expect(n('wWiIls'), greaterThan(0), reason: 'level ${l.id}');
      for (final (goal, chars) in [
        (GoalType.wood, 'wW'),
        (GoalType.ice, 'iI'),
        (GoalType.lock, 'l'),
        (GoalType.stone, 's'),
        (GoalType.acorn, 'a'),
      ]) {
        expect(l.goals[goal] ?? 0, n(chars), reason: 'level ${l.id} ${goal.name}');
      }
      for (final g in l.goals.keys.where((g) => g.isColor)) {
        expect(l.palette, contains(g.index), reason: 'level ${l.id}');
      }
      expect(l.star3, greaterThan(l.star2));
    }
  });

  test('level 1 is the full 9 x 10 board', () {
    expect((levels.first.cols, levels.first.rows), (9, 10));
  });

  // Plays every level with fresh random refills and no boosters.
  test('every level can be won without boosters', () async {
    final rates = <int, int>{};
    await Future.wait([
      for (var w = 0; w < 4; w++)
        Isolate.run(
          () => [
            for (var i = w; i < levels.length; i += 4)
              (
                levels[i].id,
                [for (var t = 0; t < 12; t++) play(levels[i], 777000 + t)]
                    .where((s) => s.status == GameStatus.won)
                    .length,
              ),
          ],
        ).then((r) {
          for (final (id, wins) in r) {
            rates[id] = wins;
          }
        }),
    ]);
    int sum(int from, int to) => [for (var i = from; i <= to; i++) rates[i]!].fold(0, (a, n) => a + n);
    // ignore: avoid_print
    print('Bot wins per 20 levels, of 240: ${[for (var i = 1; i <= 81; i += 20) sum(i, i + 19)]}');
    expect(rates.entries.where((e) => e.value < 2).map((e) => e.key), isEmpty, reason: 'too hard');
    expect(sum(1, 20), greaterThan(sum(81, 100)), reason: 'difficulty should rise');
  }, timeout: const Timeout(Duration(minutes: 4)));
}

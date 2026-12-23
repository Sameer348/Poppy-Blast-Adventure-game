import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poppy_blast_adventure/l10n/strings.dart';
import 'package:poppy_blast_adventure/main.dart';
import 'package:poppy_blast_adventure/models/booster.dart';
import 'package:poppy_blast_adventure/models/level.dart';
import 'package:poppy_blast_adventure/screens/game_screen.dart';
import 'package:poppy_blast_adventure/screens/map_screen.dart';
import 'package:poppy_blast_adventure/screens/rewards_screen.dart';
import 'package:poppy_blast_adventure/services/progress_store.dart';
import 'package:poppy_blast_adventure/widgets/board_view.dart';
import 'package:poppy_blast_adventure/widgets/common.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Characters idle forever, so pumpAndSettle would never return.
Future<void> wait(WidgetTester t, [double seconds = 1]) async {
  for (var i = 0; i < seconds * 30; i++) {
    await t.pump(const Duration(milliseconds: 34));
  }
}

Future<ProgressStore> open(WidgetTester t, {Size size = const Size(390, 844)}) async {
  t.view
    ..devicePixelRatio = 2
    ..physicalSize = size * 2;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({});
  final store = await ProgressStore.load();
  await t.pumpWidget(PoppyBlastApp(store: store));
  await wait(t, 0.5);
  return store;
}

/// A board where every tap wins or loses quickly.
Level tiny({int moves = 1, int goal = 1, Map<GoalType, int>? goals}) => Level(
  id: 1,
  moves: moves,
  palette: const [0, 1, 2],
  goals: goals ?? {GoalType.score: goal},
  grid: const ['.....', '.....', '.....', '.....'],
  star2: 2,
  star3: 3,
);

Future<void> openLevel(WidgetTester t, Level level) async {
  final nav = t.state<NavigatorState>(find.byType(Navigator).first);
  nav.push(gameRoute<void>(GameScreen(level: level, seed: 3)));
  await wait(t, 2);
}

/// Taps the first group or power-up on the board.
Future<void> playOne(WidgetTester t) async {
  final view = t.widget<BoardView>(find.byType(BoardView));
  final b = view.session.board;
  final x = b.groups().first.first;
  await tapCell(t, x.r, x.c);
}

Future<void> tapCell(WidgetTester t, int r, int c) async {
  final b = t.widget<BoardView>(find.byType(BoardView)).session.board;
  final box = t.getRect(find.byType(BoardView));
  await t.tapAt(box.topLeft + Offset((c + 0.5) * box.width / b.cols, (r + 0.5) * box.height / b.rows));
}

void main() {
  setUpAll(() => levels = Level.parseAll(File('assets/levels/levels.json').readAsStringSync()));

  testWidgets('home leads to every screen and back', (t) async {
    await open(t);
    await t.tap(find.bySemanticsLabel('Settings'));
    await wait(t);
    expect(find.text('Reset progress'), findsWidgets);
    await t.tap(find.bySemanticsLabel('Close').last);
    await wait(t);

    await t.tap(find.text('Rewards').last);
    await wait(t);
    expect(find.byType(RewardsScreen), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Back'));
    await wait(t);

    await t.tap(find.text('Map').last);
    await wait(t);
    expect(find.byType(MapScreen), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Level 2, locked'), warnIfMissed: false);
    await wait(t);
    expect(find.byType(GameScreen), findsNothing);
    await t.tap(find.bySemanticsLabel(RegExp('^Level 1, ')));
    await wait(t);
    expect(find.byType(GameScreen), findsOneWidget);
  });

  testWidgets('winning saves the level, pays coins and opens the next one', (t) async {
    final store = await open(t);
    await openLevel(t, tiny(moves: 3));
    await playOne(t);
    await wait(t, 8);
    expect(find.text('Level complete!'), findsWidgets);
    expect(store.starsOf(1), 3);
    expect(store.coins, 150 + 50);
    await t.tap(find.text('Next level').last);
    await wait(t, 2);
    expect(t.widget<GameScreen>(find.byType(GameScreen)).level.id, 2);
  });

  testWidgets('losing offers extra moves for coins, then a retry', (t) async {
    final store = await open(t);
    await openLevel(t, tiny(goal: 999999));
    await playOne(t);
    await wait(t, 3);
    expect(find.text('Out of moves'), findsWidgets);
    await t.tap(find.textContaining('+5 moves').last);
    await wait(t);
    expect(store.coins, 50);
    var s = t.widget<BoardView>(find.byType(BoardView)).session;
    expect(s.movesLeft, 5);
    for (var i = 0; i < 5; i++) {
      await playOne(t);
      await wait(t, 3);
    }
    await t.tap(find.text('Try again').last);
    await wait(t, 2);
    s = t.widget<BoardView>(find.byType(BoardView)).session;
    expect(s.movesLeft, 1);
    expect(store.starsOf(1), 0);
  });

  testWidgets('a booster is spent only when it fires', (t) async {
    final store = await open(t);
    await openLevel(t, tiny(moves: 9, goal: 999999));
    await t.tap(find.bySemanticsLabel('Hammer, 2'));
    await wait(t, 0.3);
    expect(find.text('Tap anything to smash it'), findsOneWidget);
    expect(store.owned(BoosterType.hammer), 2);
    await t.tap(find.bySemanticsLabel('Hammer, 2')); // change of mind
    await wait(t, 0.3);
    expect(find.text('Tap anything to smash it'), findsNothing);
    await t.tap(find.bySemanticsLabel('Hammer, 2'));
    await wait(t, 0.3);
    await tapCell(t, 1, 1);
    await wait(t, 2);
    expect(store.owned(BoosterType.hammer), 1);
    expect(t.widget<BoardView>(find.byType(BoardView)).session.movesLeft, 9);
  });

  testWidgets('an empty booster can be bought with coins', (t) async {
    final store = await open(t);
    store.boosters[BoosterType.hammer] = 0;
    store.commit();
    await openLevel(t, tiny(moves: 9, goal: 999999));
    await t.tap(find.bySemanticsLabel('Hammer, 0'));
    await wait(t);
    await t.tap(find.textContaining('Buy 1').last);
    await wait(t);
    expect(store.coins, 90);
    expect(store.owned(BoosterType.hammer), 1);
    expect(find.text('Tap anything to smash it'), findsOneWidget);
  });

  testWidgets('going to the background pauses; leaving returns home', (t) async {
    await open(t);
    await openLevel(t, tiny(moves: 9, goal: 999999));
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    await wait(t);
    expect(find.text('Paused'), findsWidgets);
    await t.tap(find.text('Leave level').last);
    await wait(t);
    expect(find.byType(GameScreen), findsNothing);
  });

  testWidgets('daily reward and reset work from the screens', (t) async {
    final store = await open(t);
    await t.tap(find.text('Rewards').last);
    await wait(t);
    await t.tap(find.text('Claim').last);
    await wait(t);
    expect(find.text('You got'), findsWidgets);
    expect(store.coins, 200);
    await t.tap(find.text('Great!').last);
    await wait(t);
    expect(find.text('Come back tomorrow'), findsWidgets);
    await t.tap(find.bySemanticsLabel('Back'));
    await wait(t);
    await t.tap(find.bySemanticsLabel('Settings'));
    await wait(t);
    await t.tap(find.text('Reset progress').last);
    await wait(t);
    await t.tap(find.text('Erase').last);
    await wait(t);
    expect(store.coins, 150);
  });

  // Overflow or layout errors fail these on their own.
  for (final (name, size) in [
    ('small phone', const Size(320, 568)),
    ('16:9 phone', const Size(360, 640)),
    ('tall phone', const Size(440, 956)),
    ('tablet', const Size(1032, 1376)),
  ]) {
    testWidgets('layout holds on a $name', (t) async {
      final store = await open(t, size: size);
      const s = Strings();
      await t.tap(find.text(s('map')).last);
      await wait(t);
      await t.tap(find.byIcon(Icons.arrow_back_rounded).last);
      await wait(t);
      await t.tap(find.text(s('rewards')).last);
      await wait(t);
      await t.tap(find.byIcon(Icons.arrow_back_rounded).last);
      await wait(t);
      await t.tap(find.byIcon(Icons.settings_rounded));
      await wait(t);
      await t.tap(find.byIcon(Icons.close_rounded).last);
      await wait(t);
      await openLevel(t, levels[40]);
      expect(t.getSize(find.byType(BoardView)).width, greaterThan(size.width * 0.5));
      await t.tap(find.byIcon(Icons.pause_rounded));
      await wait(t);
      await t.tap(find.text(s('quit')).last);
      await wait(t);
      await openLevel(t, tiny());
      await playOne(t);
      await wait(t, 6);
      expect(find.text(s('victory')), findsWidgets);
      expect(store.starsOf(1), greaterThan(0));
    });
  }
}

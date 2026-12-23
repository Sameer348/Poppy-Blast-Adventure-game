// Renders the real screens and the feature graphic to store/ without a device:
//   flutter test tool/screenshots_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poppy_blast_adventure/art/characters.dart';
import 'package:poppy_blast_adventure/art/piece_art.dart';
import 'package:poppy_blast_adventure/art/scenery.dart';
import 'package:poppy_blast_adventure/game/board.dart';
import 'package:poppy_blast_adventure/main.dart';
import 'package:poppy_blast_adventure/models/level.dart';
import 'package:poppy_blast_adventure/screens/game_screen.dart';
import 'package:poppy_blast_adventure/screens/map_screen.dart';
import 'package:poppy_blast_adventure/screens/rewards_screen.dart';
import 'package:poppy_blast_adventure/services/progress_store.dart';
import 'package:poppy_blast_adventure/theme/app_theme.dart';
import 'package:poppy_blast_adventure/widgets/board_view.dart';
import 'package:poppy_blast_adventure/widgets/common.dart';
import 'package:poppy_blast_adventure/widgets/logo.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bot.dart';

Future<void> font(String family, String path) async {
  final loader = FontLoader(family)..addFont(File(path).readAsBytes().then((b) => ByteData.sublistView(b)));
  await loader.load();
}

Future<void> save(WidgetTester t, GlobalKey root, double ratio, String path) async {
  final boundary = root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await t.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: ratio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File(path)
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    await font('Fredoka', 'assets/fonts/Fredoka-SemiBold.ttf');
    await font('Nunito', 'assets/fonts/Nunito-ExtraBold.ttf');
    final sdk = File(Platform.resolvedExecutable).parent.path.split('/bin/cache/').first;
    await font('MaterialIcons', '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('feature graphic', (t) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1024, 500);
    addTearDown(t.view.reset);
    final root = GlobalKey();
    Widget at(double x, double y, double size, void Function(Canvas) draw, [double turn = 0]) => Positioned(
      left: x,
      top: y,
      child: Transform.rotate(
        angle: turn,
        child: ArtIcon(draw, size: size),
      ),
    );
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: RepaintBoundary(
          key: root,
          child: Material(
            child: Stack(
              children: [
                const Positioned.fill(child: Scenery(0)),
                at(660, 40, 330, (c) => CharacterArt.draw(c, Cast.poppy, Mood.happy, 0.18)),
                at(600, 335, 120, (c) => PieceArt.cube(c, 3), -0.12),
                at(716, 352, 120, (c) => PieceArt.cube(c, 2)),
                at(832, 340, 120, (c) => PieceArt.cube(c, 1), 0.12),
                at(612, 60, 92, PieceArt.bomb, -0.15),
                at(926, 210, 84, PieceArt.rainbow),
                const Positioned(left: 50, top: 70, child: GameLogo(width: 530)),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 100));
    await save(t, root, 1, 'store/feature_graphic_1024x500.png');
  });

  // 6.9-inch iPhone, 13-inch iPad, and a 9:16 phone because Google Play refuses anything
  // taller than 2:1.
  for (final (folder, size, ratio, padding) in [
    ('app_store', const Size(1320, 2868), 3.0, const FakeViewPadding(top: 186, bottom: 102)),
    ('app_store_ipad', const Size(2064, 2752), 2.0, const FakeViewPadding(top: 48, bottom: 40)),
    ('google_play', const Size(1080, 1920), 3.0, const FakeViewPadding(top: 72)),
  ]) {
    testWidgets('screenshots for $folder', (t) async {
      t.view
        ..devicePixelRatio = ratio
        ..physicalSize = size
        ..padding = padding;
      addTearDown(t.view.reset);
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues({});
      levels = Level.parseAll(File('assets/levels/levels.json').readAsStringSync());
      final store = await ProgressStore.load();
      final root = GlobalKey();
      await t.pumpWidget(
        RepaintBoundary(
          key: root,
          child: PoppyBlastApp(store: store),
        ),
      );
      NavigatorState nav() => t.state<NavigatorState>(find.byType(Navigator).first);
      Future<void> wait(double s) async {
        for (var i = 0; i < s * 60; i++) {
          await t.pump(const Duration(microseconds: 16667));
        }
      }

      Future<void> shot(String name) => save(t, root, ratio, 'store/screenshots/$folder/$name.png');

      Future<void> tapCell(Cell x) async {
        final b = t.widget<BoardView>(find.byType(BoardView)).session.board;
        final box = t.getRect(find.byType(BoardView));
        await t.tapAt(box.topLeft + Offset((x.c + 0.5) * box.width / b.cols, (x.r + 0.5) * box.height / b.rows));
      }

      for (var i = 1; i <= 26; i++) {
        store.completeLevel(i, i % 4 == 0 ? 2 : 3);
      }
      await wait(1);
      await shot('1_home');

      for (final (id, name) in [(27, '2_game'), (43, '4_blast'), (66, '7_canyon')]) {
        nav().push(gameRoute<void>(GameScreen(level: levels[id - 1], seed: 5)));
        await wait(2);
        final s = t.widget<BoardView>(find.byType(BoardView)).session;
        for (var i = 0; i < 6; i++) {
          final m = pickMove(s, i);
          if (m != null) await tapCell(m);
          await wait(1.8);
        }
        if (id == 43) {
          final power = s.board.allCells.where((x) => s.board.at(x)?.isPower ?? false);
          await tapCell(power.isEmpty ? pickMove(s, 1)! : power.first);
          await wait(0.16);
        }
        await shot(name);
        await wait(2);
        nav().pop();
        await wait(1);
      }

      nav().push(gameRoute<void>(const MapScreen()));
      await wait(1);
      await shot('3_map');
      nav().pop();
      await wait(1);
      nav().push(gameRoute<void>(const RewardsScreen()));
      await wait(1);
      await shot('5_rewards');
      nav().pop();
      await wait(1);

      final easy = Level(
        id: 27,
        moves: 6,
        palette: const [0, 1, 2],
        goals: const {GoalType.score: 40},
        grid: levels[26].grid,
        star2: 500,
        star3: 900,
      );
      nav().push(gameRoute<void>(GameScreen(level: easy, seed: 5)));
      await wait(2);
      await tapCell(pickMove(t.widget<BoardView>(find.byType(BoardView)).session, 1)!);
      await wait(5.6);
      await shot('6_victory');
      await wait(2);
      await t.tap(find.text('Home').last);
      await wait(1);
      await t.tap(find.byIcon(Icons.settings_rounded));
      await wait(1);
      await shot('8_settings');
    });
  }
}

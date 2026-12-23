// Renders the app icon layers and an art overview from the in-game art.
//   flutter test tool/render_art_test.dart && python3 tool/make_icons.py
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poppy_blast_adventure/art/characters.dart';
import 'package:poppy_blast_adventure/art/piece_art.dart';
import 'package:poppy_blast_adventure/art/scenery.dart';
import 'package:poppy_blast_adventure/models/piece.dart';
import 'package:poppy_blast_adventure/theme/app_theme.dart';

Future<void> save(String path, int w, int h, void Function(Canvas) draw) async {
  final rec = ui.PictureRecorder();
  draw(Canvas(rec));
  final image = await rec.endRecording().toImage(w, h);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(data!.buffer.asUint8List());
}

void background(Canvas c) {
  const r = Rect.fromLTWH(0, 0, 1024, 1024);
  c.drawRect(
    r,
    Paint()
      ..shader = const RadialGradient(
        center: Alignment(0, -0.2),
        radius: 0.9,
        colors: [Color(0xFFB9F1FF), Color(0xFF2F9BFF)],
      ).createShader(r),
  );
  for (var i = 0; i < 14; i++) {
    final a = i * 2 * pi / 14;
    c.drawPath(
      Path()
        ..moveTo(512, 480)
        ..lineTo(512 + cos(a) * 1200, 480 + sin(a) * 1200)
        ..lineTo(512 + cos(a + 0.22) * 1200, 480 + sin(a + 0.22) * 1200)
        ..close(),
      Paint()..color = const Color(0x38FFFFFF),
    );
  }
}

/// Poppy bursting out over a row of cubes, inside the central [size].
void foreground(Canvas c, double size) {
  c.save();
  c.translate((1024 - size) / 2, (1024 - size) / 2);
  c.scale(size);
  void at(double x, double y, double s, void Function(Canvas) d, [double turn = 0]) {
    c.save();
    c.translate(x, y);
    c.rotate(turn);
    c.scale(s);
    c.translate(-0.5, -0.5);
    d(c);
    c.restore();
  }

  at(0.5, 0.62, 1.32, (c) => CharacterArt.draw(c, Cast.poppy, Mood.happy, 0.18));
  at(0.17, 0.84, 0.34, (c) => PieceArt.cube(c, 3), -0.14);
  at(0.83, 0.84, 0.34, (c) => PieceArt.cube(c, 1), 0.14);
  at(0.5, 0.88, 0.36, (c) => PieceArt.cube(c, 2));
  c.restore();
}

void main() {
  testWidgets('render', (t) async {
    await t.runAsync(() async {
      await save('build/art/icon.png', 1024, 1024, (c) {
        background(c);
        foreground(c, 940);
      });
      await save('build/art/icon_bg.png', 1024, 1024, background);
      await save('build/art/icon_fg.png', 1024, 1024, (c) => foreground(c, 640));
      final pieces = <void Function(Canvas)>[
        for (var i = 0; i < 6; i++) (c) => PieceArt.cube(c, i),
        (c) => PieceArt.rocket(c, 0, vertical: false),
        (c) => PieceArt.rocket(c, 0, vertical: true),
        PieceArt.bomb,
        PieceArt.rainbow,
        PieceArt.hammer,
        PieceArt.acorn,
        (c) => PieceArt.wood(c, 1),
        (c) => PieceArt.wood(c, 2),
        PieceArt.stone,
        (c) => PieceArt.piece(c, PieceType.cube, color: 4, ice: 1),
        (c) => PieceArt.piece(c, PieceType.cube, color: 4, ice: 2),
        (c) => PieceArt.piece(c, PieceType.cube, color: 5, locked: true),
        PieceArt.coin,
        PieceArt.star,
        PieceArt.chest,
        (c) => PieceArt.chest(c, open: true),
        for (final w in Cast.values)
          for (final m in Mood.values) (c) => CharacterArt.draw(c, w, m, 0.18),
      ];
      await save('build/art/sheet.png', 1280, 640, (c) {
        c.drawRect(const Rect.fromLTWH(0, 0, 1280, 640), Paint()..color = Palette.board);
        for (var i = 0; i < pieces.length; i++) {
          c.save();
          c.translate(12 + (i % 8) * 158, 8 + (i ~/ 8) * 158);
          c.scale(146);
          pieces[i](c);
          c.restore();
        }
      });
      await save('build/art/worlds.png', 1500, 640, (c) {
        for (var i = 0; i < 5; i++) {
          c.save();
          c.translate(i * 300, 0);
          c.clipRect(const Rect.fromLTWH(0, 0, 296, 640));
          SceneryPainter(i).paint(c, const Size(296, 640));
          c.restore();
        }
      });
    });
  });
}

import 'package:flutter/material.dart';

/// Shared colours. Text on cream uses [ink]; text on colour is white with an
/// ink outline (see GameText), which keeps it readable on any backdrop.
abstract final class Palette {
  static const ink = Color(0xFF43215C);
  static const inkSoft = Color(0xFF75578C);
  static const cream = Color(0xFFFFF8EA);
  static const creamDeep = Color(0xFFFFE7C2);
  static const poppy = Color(0xFFFF4D5E);
  static const gold = Color(0xFFFFC52E);
  static const leaf = Color(0xFF4CC95B);
  static const sky = Color(0xFF39A9FF);
  static const plum = Color(0xFF8B4DDB);
  static const board = Color(0xFF3A1D6B);

  /// Cube colours: poppy red, dew blue, leaf green, sun yellow, berry, amber.
  static const cubes = [
    Color(0xFFFF4356),
    Color(0xFF2F9BFF),
    Color(0xFF3FC653),
    Color(0xFFFFCB21),
    Color(0xFFA953F0),
    Color(0xFFFF8A1F),
  ];
}

Color lighten(Color c, double t) => Color.lerp(c, Colors.white, t)!;
Color darken(Color c, double t) => Color.lerp(c, const Color(0xFF2A0F4A), t)!;

abstract final class Motion {
  static const out = Cubic(0.23, 1, 0.32, 1);
  static const inOut = Cubic(0.77, 0, 0.175, 1);
  static const press = Duration(milliseconds: 120);
  static const page = Duration(milliseconds: 320);
}

/// One look per 20 levels.
class WorldTheme {
  const WorldTheme(this.nameKey, this.sky, this.far, this.near, this.ground, this.accent);
  final String nameKey;
  final List<Color> sky;
  final Color far, near, ground, accent;

  static const all = [
    WorldTheme(
      'world0',
      [Color(0xFF58C7FF), Color(0xFFBDF0FF), Color(0xFFFFF3C9)],
      Color(0xFF9BE38A),
      Color(0xFF62C95C),
      Color(0xFF3FA94C),
      Color(0xFFFF4D5E),
    ),
    WorldTheme(
      'world1',
      [Color(0xFFFF9E57), Color(0xFFFFCE7A), Color(0xFFFFF0B8)],
      Color(0xFFF0B24E),
      Color(0xFFD98431),
      Color(0xFFA95B25),
      Color(0xFFFFD447),
    ),
    WorldTheme(
      'world2',
      [Color(0xFF6A8DFF), Color(0xFFA9D4FF), Color(0xFFF1FBFF)],
      Color(0xFFCDE9FF),
      Color(0xFF9CCBF5),
      Color(0xFF6FA5E3),
      Color(0xFFFFFFFF),
    ),
    WorldTheme(
      'world3',
      [Color(0xFFFF7E8A), Color(0xFFFFB08A), Color(0xFFFFE2B0)],
      Color(0xFFE79A7A),
      Color(0xFFC96F62),
      Color(0xFF9A4A58),
      Color(0xFF6AD0B0),
    ),
    WorldTheme(
      'world4',
      [Color(0xFF35208A), Color(0xFF7A3FC4), Color(0xFFF08BC8)],
      Color(0xFF7A4BC9),
      Color(0xFF5A34A8),
      Color(0xFF3F2286),
      Color(0xFFFFE36B),
    ),
  ];
}

ThemeData buildTheme() => ThemeData(
  useMaterial3: true,
  fontFamily: 'Nunito',
  colorScheme: ColorScheme.fromSeed(seedColor: Palette.plum),
  scaffoldBackgroundColor: const Color(0xFF58C7FF),
  splashFactory: NoSplash.splashFactory,
);

/// Everything that can sit in a board cell.
enum PieceType { cube, rocketH, rocketV, bomb, rainbow, wood, stone, acorn }

class Piece {
  Piece(this.id, this.type, {this.color = 0, this.hp = 1, this.ice = 0, this.locked = false});

  /// Stable identity, so the view can animate a piece from old to new cell.
  final int id;
  final PieceType type;

  /// Cube colour (0-5). For a rainbow ball, the colour it clears.
  int color;

  /// Hits left for wood.
  int hp;

  /// Ice layers over a cube.
  int ice;

  /// Chained cube: opens when its own colour is blasted next to it.
  bool locked;

  bool get isPower =>
      type == PieceType.rocketH || type == PieceType.rocketV || type == PieceType.bomb || type == PieceType.rainbow;

  /// Wood, stone and frozen cubes hold their place and block falling pieces.
  bool get isStatic => type == PieceType.wood || type == PieceType.stone || ice > 0;

  bool get isFreeCube => type == PieceType.cube && ice == 0 && !locked;

  Piece copy() => Piece(id, type, color: color, hp: hp, ice: ice, locked: locked);
}

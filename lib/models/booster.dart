/// Boosters the player owns and can fire at any cell without using a move.
enum BoosterType {
  hammer(60),
  rocket(90),
  bomb(120),
  rainbow(160);

  const BoosterType(this.price);

  /// Cost in earned coins.
  final int price;
}

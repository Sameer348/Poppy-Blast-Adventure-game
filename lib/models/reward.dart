import 'booster.dart';

/// Coins and boosters handed to the player.
class Reward {
  const Reward({this.coins = 0, this.boosters = const {}});
  final int coins;
  final Map<BoosterType, int> boosters;

  /// Seven-day login cycle; the last day is the big one.
  static const daily = [
    Reward(coins: 50),
    Reward(coins: 40, boosters: {BoosterType.hammer: 1}),
    Reward(coins: 90),
    Reward(coins: 40, boosters: {BoosterType.rocket: 1}),
    Reward(coins: 130),
    Reward(coins: 40, boosters: {BoosterType.bomb: 1}),
    Reward(coins: 200, boosters: {BoosterType.rainbow: 1, BoosterType.hammer: 1}),
  ];

  /// Chest for finishing every tenth level.
  static Reward levelChest(int index) => Reward(
    coins: 100 + 20 * index,
    boosters: {BoosterType.values[index % 4]: 2, BoosterType.values[(index + 1) % 4]: 1},
  );

  /// Chest for every [starsPerChest] stars.
  static const starsPerChest = 20;
  static Reward starChest(int index) =>
      Reward(coins: 80 + 10 * index, boosters: {BoosterType.values[(index + 2) % 4]: 1});
}

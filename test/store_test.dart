import 'package:flutter_test/flutter_test.dart';
import 'package:poppy_blast_adventure/models/booster.dart';
import 'package:poppy_blast_adventure/models/reward.dart';
import 'package:poppy_blast_adventure/services/progress_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('winning unlocks the next level only', () async {
    final s = await ProgressStore.load();
    expect(s.isUnlocked(1), isTrue);
    expect(s.isUnlocked(2), isFalse);
    s.completeLevel(1, 2);
    expect(s.isUnlocked(2), isTrue);
    expect(s.isUnlocked(3), isFalse);
    expect(s.current(100), 2);
  });

  test('everything is restored after a restart', () async {
    final a = await ProgressStore.load();
    a.completeLevel(1, 3);
    a.buyBooster(BoosterType.hammer);
    a.claimDaily(DateTime(2026, 5, 1));
    a
      ..music = false
      ..commit();
    final b = await ProgressStore.load();
    expect(b.starsOf(1), 3);
    expect(b.coins, a.coins);
    expect(b.owned(BoosterType.hammer), 3);
    expect(b.music, isFalse);
    expect(b.sound, isTrue);
    expect(b.dailyReady(DateTime(2026, 5, 1, 23)), isFalse);
  });

  test('a damaged save is kept aside and the game still starts', () async {
    SharedPreferences.setMockInitialValues({'progress_v1': '{oops'});
    final s = await ProgressStore.load();
    expect(s.current(100), 1);
    expect(s.owned(BoosterType.bomb), 2);
    expect((await SharedPreferences.getInstance()).getString('progress_v1_damaged'), '{oops');
  });

  test('a worse replay keeps the best stars and pays little', () async {
    final s = await ProgressStore.load();
    expect(s.completeLevel(1, 2), 40);
    expect(s.completeLevel(1, 1), 5);
    expect(s.starsOf(1), 2);
    expect(s.completeLevel(1, 3), 15);
  });

  test('boosters and coins never go below zero', () async {
    final s = await ProgressStore.load();
    for (var i = 0; i < 5; i++) {
      s.spendBooster(BoosterType.bomb);
    }
    expect(s.owned(BoosterType.bomb), 0);
    expect(s.buyBooster(BoosterType.rainbow), isFalse); // 160 > 150
    expect(s.coins, 150);
    expect(s.spendCoins(151), isFalse);
  });

  test('daily rewards: once a day, streak, missed day, clock set back', () async {
    final s = await ProgressStore.load();
    final d = DateTime(2026, 3, 27); // crosses a daylight-saving change in Europe
    for (var i = 0; i < 9; i++) {
      final day = DateTime(d.year, d.month, d.day + i, 8);
      expect(s.dailyIndex(day), i % 7);
      expect(s.claimDaily(day), Reward.daily[i % 7]);
      expect(s.claimDaily(day), isNull);
    }
    expect(s.claimDaily(DateTime(2026, 3, 1)), isNull);
    expect(s.dailyIndex(DateTime(2026, 4, 20)), 0);
  });

  test('chests open once per milestone', () async {
    final s = await ProgressStore.load();
    expect(s.openLevelChest(), isNull);
    for (var i = 1; i <= 10; i++) {
      s.completeLevel(i, 2);
    }
    expect(s.openLevelChest(), isNotNull);
    expect(s.openLevelChest(), isNull);
    expect(s.openStarChest(), isNotNull);
    expect(s.openStarChest(), isNull);
  });

  test('reset wipes progress but not settings or the daily limit', () async {
    final s = await ProgressStore.load();
    final now = DateTime(2026, 5, 1);
    s
      ..completeLevel(1, 3)
      ..claimDaily(now)
      ..sound = false
      ..reset();
    expect(s.totalStars, 0);
    expect(s.coins, 150);
    expect(s.sound, isFalse);
    expect(s.dailyReady(now), isFalse);
    expect((await ProgressStore.load()).totalStars, 0);
  });
}

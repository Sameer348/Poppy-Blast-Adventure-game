import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/booster.dart';
import '../models/reward.dart';

/// All player progress and settings, saved on this device only.
class ProgressStore extends ChangeNotifier {
  ProgressStore._(this._prefs);

  static const _key = 'progress_v1';
  final SharedPreferences _prefs;

  final Map<int, int> _stars = {};
  int coins = 0;
  final Map<BoosterType, int> boosters = {};
  int levelChests = 0;
  int starChests = 0;
  int _lastDaily = 0;
  int _streak = 0;

  bool music = true;
  bool sound = true;
  bool vibration = true;

  static Future<ProgressStore> load() async {
    final store = ProgressStore._(await SharedPreferences.getInstance());
    store._newGame();
    final raw = store._prefs.getString(_key);
    if (raw != null) {
      try {
        store._read(jsonDecode(raw) as Map<String, dynamic>);
      } catch (e) {
        // Keep the unreadable save for recovery and start from defaults.
        debugPrint('Save data unreadable: $e');
        await store._prefs.setString('${_key}_damaged', raw);
        store._newGame();
      }
    }
    return store;
  }

  void _newGame() {
    _stars.clear();
    coins = 150;
    for (final b in BoosterType.values) {
      boosters[b] = 2;
    }
    levelChests = starChests = _lastDaily = _streak = 0;
  }

  void _read(Map<String, dynamic> j) {
    int count(Object? v) => v is int && v > 0 ? v : 0;
    for (final e in (j['stars'] as Map<String, dynamic>).entries) {
      _stars[int.parse(e.key)] = count(e.value).clamp(1, 3);
    }
    coins = count(j['coins']);
    final owned = j['boosters'] as Map<String, dynamic>;
    for (final b in BoosterType.values) {
      boosters[b] = count(owned[b.name]);
    }
    levelChests = count(j['levelChests']);
    starChests = count(j['starChests']);
    _lastDaily = count(j['lastDaily']);
    _streak = count(j['streak']);
    music = j['music'] != false;
    sound = j['sound'] != false;
    vibration = j['vibration'] != false;
  }

  /// Saves now and refreshes the UI. Call after changing a setting.
  void commit() {
    _prefs.setString(
      _key,
      jsonEncode({
        'stars': {for (final e in _stars.entries) '${e.key}': e.value},
        'coins': coins,
        'boosters': {for (final e in boosters.entries) e.key.name: e.value},
        'levelChests': levelChests,
        'starChests': starChests,
        'lastDaily': _lastDaily,
        'streak': _streak,
        'music': music,
        'sound': sound,
        'vibration': vibration,
      }),
    );
    notifyListeners();
  }

  // ---- Levels ----

  int starsOf(int level) => _stars[level] ?? 0;
  int get totalStars => _stars.values.fold(0, (a, n) => a + n);
  int get completed => _stars.length;

  /// Levels open in order: each win unlocks the next.
  bool isUnlocked(int level) => level == 1 || _stars.containsKey(level - 1);

  /// The next level to play.
  int current(int levelCount) {
    for (var i = 1; i <= levelCount; i++) {
      if (!_stars.containsKey(i)) return i;
    }
    return levelCount;
  }

  /// Records a win and returns the coins earned. Replays only pay for
  /// newly gained stars, plus a small thank-you.
  int completeLevel(int level, int stars) {
    final before = starsOf(level);
    final earned = (before == 0 ? 20 : 5) + 10 * (stars > before ? stars - before : 0);
    if (stars > before) _stars[level] = stars;
    coins += earned;
    commit();
    return earned;
  }

  // ---- Boosters and coins ----

  int owned(BoosterType b) => boosters[b] ?? 0;

  void spendBooster(BoosterType b) {
    if (owned(b) == 0) return;
    boosters[b] = owned(b) - 1;
    commit();
  }

  bool spendCoins(int amount) {
    if (coins < amount) return false;
    coins -= amount;
    commit();
    return true;
  }

  bool buyBooster(BoosterType b) {
    if (coins < b.price) return false;
    boosters[b] = owned(b) + 1;
    return spendCoins(b.price);
  }

  void _give(Reward r) {
    coins += r.coins;
    r.boosters.forEach((b, n) => boosters[b] = owned(b) + n);
  }

  // ---- Rewards ----

  static int _day(DateTime d) =>
      DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;

  /// A clock set back does not hand out a second reward.
  bool dailyReady(DateTime now) => _day(now) > _lastDaily;

  /// Position in the seven-day cycle of the next (or today's) reward.
  int dailyIndex(DateTime now) {
    final day = _day(now);
    if (day <= _lastDaily) return (_streak - 1) % 7;
    return day == _lastDaily + 1 ? _streak % 7 : 0;
  }

  Reward? claimDaily(DateTime now) {
    if (!dailyReady(now)) return null;
    final index = dailyIndex(now);
    _streak = index + 1;
    _lastDaily = _day(now);
    _give(Reward.daily[index]);
    commit();
    return Reward.daily[index];
  }

  bool get levelChestReady => completed ~/ 10 > levelChests;
  bool get starChestReady => totalStars ~/ Reward.starsPerChest > starChests;
  bool rewardWaiting(DateTime now) => dailyReady(now) || levelChestReady || starChestReady;

  Reward? openLevelChest() {
    if (!levelChestReady) return null;
    final r = Reward.levelChest(levelChests++);
    _give(r);
    commit();
    return r;
  }

  Reward? openStarChest() {
    if (!starChestReady) return null;
    final r = Reward.starChest(starChests++);
    _give(r);
    commit();
    return r;
  }

  /// Wipes progress but keeps the sound settings, and remembers
  /// today's daily reward so a reset cannot be used to claim it twice.
  void reset() {
    final last = _lastDaily, streak = _streak;
    _newGame();
    _lastDaily = last;
    _streak = streak;
    commit();
  }
}

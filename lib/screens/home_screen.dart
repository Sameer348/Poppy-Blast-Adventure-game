import 'package:flutter/material.dart';

import '../art/characters.dart';
import '../art/piece_art.dart';
import '../art/scenery.dart';
import '../l10n/strings.dart';
import '../main.dart';
import '../models/level.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import 'game_screen.dart';
import 'map_screen.dart';
import 'rewards_screen.dart';
import 'settings_panel.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final store = StoreScope.of(context);
    final level = store.current(levels.length);
    void go(Widget page) => Navigator.of(context).push(gameRoute<void>(page));

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Scenery(Level.worldOf(level), horizon: 0.5),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Row(
                        children: [
                          Counter(icon: PieceArt.coin, value: store.coins, label: s('coins', store.coins)),
                          const SizedBox(width: 10),
                          Counter(icon: starArt, value: store.totalStars, label: s('stars', store.totalStars)),
                          const Spacer(),
                          RoundButton(
                            icon: Icons.settings_rounded,
                            label: s('settings'),
                            onTap: () => showSettings(context),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) {
                          final h = box.maxHeight, w = box.maxWidth;
                          final cast = (h * 0.4).clamp(80.0, w * 0.42);
                          return Column(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              GameLogo(width: (h * 0.72).clamp(160.0, w * 0.86)),
                              SizedBox(
                                height: cast,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    CharacterView(Cast.buzzby, size: cast * 0.62, phase: 1.3),
                                    CharacterView(Cast.poppy, size: cast),
                                    CharacterView(Cast.nibs, size: cast * 0.66, phase: 2.1),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    _PlayButton(
                      text: s('play'),
                      level: s('level', level),
                      onTap: () => go(GameScreen(level: levels[level - 1])),
                    ),
                    const SizedBox(height: 16),
                    _ProgressBar(value: store.completed / levels.length, label: s('progress', store.completed)),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Row(
                        children: [
                          Expanded(
                            child: CandyButton(
                              text: s('map'),
                              icon: Icons.map_rounded,
                              color: Palette.sky,
                              onTap: () => go(const MapScreen()),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Badge(
                              isLabelVisible: store.rewardWaiting(DateTime.now()),
                              smallSize: 18,
                              backgroundColor: Palette.poppy,
                              child: SizedBox(
                                width: double.infinity,
                                child: CandyButton(
                                  text: s('rewards'),
                                  icon: Icons.card_giftcard_rounded,
                                  color: Palette.plum,
                                  onTap: () => go(const RewardsScreen()),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.text, required this.level, required this.onTap});
  final String text, level;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    label: '$text, $level',
    child: Container(
      width: 250,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: candy(Palette.leaf, radius: 34, lip: 8),
      child: Column(
        children: [
          GameText(text, size: 42, outline: const Color(0xFF14612B)),
          GameText(level, size: 18, color: const Color(0xFFFFF3A6), outline: const Color(0xFF14612B)),
        ],
      ),
    ),
  );
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value, required this.label});
  final double value;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    width: 250,
    height: 30,
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(color: Palette.ink, borderRadius: BorderRadius.circular(15)),
    child: Stack(
      fit: StackFit.expand,
      children: [
        FractionallySizedBox(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: value.clamp(0.0, 1.0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFFF08A00), Color(0xFFE0561B)]),
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        Center(
          child: Text(
            label,
            style: const TextStyle(fontFamily: 'Fredoka', fontSize: 14, color: Colors.white),
          ),
        ),
      ],
    ),
  );
}

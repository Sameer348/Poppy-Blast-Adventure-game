import 'package:flutter/material.dart';

import '../art/characters.dart';
import '../art/piece_art.dart';
import '../art/scenery.dart';
import '../l10n/strings.dart';
import '../models/reward.dart';
import '../services/audio_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Shows what was just received.
Future<void> showReward(BuildContext context, Reward reward) {
  AudioService.instance.play(Sfx.chest);
  return showPanel(context, (context) {
    final s = Strings.of(context);
    return GamePanel(
      title: s('youGot'),
      color: Palette.gold,
      child: Column(
        children: [
          const ArtIcon(openChestArt, size: 130),
          const SizedBox(height: 8),
          RewardRow(reward, size: 52),
          const SizedBox(height: 18),
          CandyButton(text: s('great'), sound: Sfx.coin, onTap: () => Navigator.pop(context)),
        ],
      ),
    );
  });
}

class RewardsScreen extends StatelessWidget {
  const RewardsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final store = StoreScope.of(context);
    final now = DateTime.now();
    final ready = store.dailyReady(now);
    final today = store.dailyIndex(now);

    void give(Reward? r) {
      if (r != null) showReward(context, r);
    }

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const Scenery(1, horizon: 0.3),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  children: [
                    ScreenHeader(title: s('rewards')),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                        children: [
                          GamePanel(
                            title: s('daily'),
                            color: Palette.poppy,
                            child: Column(
                              children: [
                                LayoutBuilder(
                                  builder: (context, box) {
                                    final w = (box.maxWidth - 24) / 4;
                                    return Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        for (var i = 0; i < 7; i++)
                                          _DayCard(
                                            width: i == 6 ? w * 2 + 8 : w,
                                            label: s('day', i + 1),
                                            reward: Reward.daily[i],
                                            done: i < today || (i == today && !ready),
                                            today: i == today && ready,
                                          ),
                                      ],
                                    );
                                  },
                                ),
                                const SizedBox(height: 16),
                                CandyButton(
                                  text: ready ? s('claim') : s('tomorrow'),
                                  onTap: ready ? () => give(store.claimDaily(DateTime.now())) : null,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          _ChestCard(
                            title: s('levelChest'),
                            icon: Icons.flag_rounded,
                            have: store.completed,
                            need: (store.levelChests + 1) * 10,
                            max: 100,
                            reward: Reward.levelChest(store.levelChests),
                            onOpen: store.levelChestReady ? () => give(store.openLevelChest()) : null,
                          ),
                          const SizedBox(height: 14),
                          _ChestCard(
                            title: s('starChest'),
                            icon: Icons.star_rounded,
                            have: store.totalStars,
                            need: (store.starChests + 1) * Reward.starsPerChest,
                            max: 300,
                            reward: Reward.starChest(store.starChests),
                            onOpen: store.starChestReady ? () => give(store.openStarChest()) : null,
                          ),
                          const SizedBox(height: 10),
                          Center(child: CharacterView(Cast.nibs, mood: ready ? Mood.happy : Mood.idle, size: 110)),
                        ],
                      ),
                    ),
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

/// Back button and title used by full-screen pages.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({super.key, required this.title, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
    child: Row(
      children: [
        RoundButton(
          icon: Icons.arrow_back_rounded,
          label: MaterialLocalizations.of(context).backButtonTooltip,
          onTap: () => Navigator.maybePop(context),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: FittedBox(fit: BoxFit.scaleDown, child: GameText(title, size: 30)),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.width,
    required this.label,
    required this.reward,
    required this.done,
    required this.today,
  });
  final double width;
  final String label;
  final Reward reward;
  final bool done, today;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: 104,
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
    decoration: BoxDecoration(
      color: today ? const Color(0xFFFFF0A6) : (done ? const Color(0xFFD9F5D3) : Colors.white),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: today ? Palette.gold : const Color(0xFFEBCF9E), width: today ? 3 : 1.5),
    ),
    child: Column(
      children: [
        FittedBox(child: Text(label, style: bodyStyle.copyWith(fontSize: 13))),
        Expanded(
          child: Center(
            child: done
                ? const Icon(Icons.check_circle_rounded, color: Color(0xFF2B9A46), size: 38)
                : FittedBox(fit: BoxFit.scaleDown, child: RewardRow(reward, size: 34)),
          ),
        ),
      ],
    ),
  );
}

class _ChestCard extends StatelessWidget {
  const _ChestCard({
    required this.title,
    required this.icon,
    required this.have,
    required this.need,
    required this.max,
    required this.reward,
    required this.onOpen,
  });
  final String title;
  final IconData icon;
  final int have, need, max;
  final Reward reward;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final finished = need > max;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Palette.cream,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(color: Color(0xFFD9A45B), offset: Offset(0, 5))],
      ),
      child: Row(
        children: [
          ArtIcon(finished ? openChestArt : chestArt, size: 60),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: bodyStyle.copyWith(fontSize: 18)),
                const SizedBox(height: 6),
                FittedBox(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 20, color: Palette.plum),
                      const SizedBox(width: 4),
                      Text(finished ? '$max/$max' : '$have/$need', style: bodyStyle),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: finished ? 1 : (have / need).clamp(0.0, 1.0),
                    minHeight: 10,
                    color: const Color(0xFFF08A00),
                    backgroundColor: const Color(0xFFF1DDB8),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (!finished)
            SizedBox(
              width: 92,
              child: CandyButton(text: s('open'), size: 17, onTap: onOpen),
            ),
        ],
      ),
    );
  }
}

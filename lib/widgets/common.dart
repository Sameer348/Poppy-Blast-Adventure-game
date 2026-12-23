import 'package:flutter/material.dart';

import '../art/piece_art.dart';
import '../l10n/strings.dart';
import '../models/booster.dart';
import '../models/reward.dart';
import '../services/audio_service.dart';
import '../services/progress_store.dart';
import '../theme/app_theme.dart';

/// Makes the save data available to every screen and rebuilds on change.
class StoreScope extends InheritedNotifier<ProgressStore> {
  const StoreScope({super.key, required ProgressStore store, required super.child}) : super(notifier: store);

  static ProgressStore of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  /// For callbacks, where no rebuild is wanted.
  static ProgressStore read(BuildContext context) => context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}

/// Chunky white display text with a dark outline.
class GameText extends StatelessWidget {
  const GameText(
    this.text, {
    super.key,
    this.size = 24,
    this.color = Colors.white,
    this.outline = Palette.ink,
    this.align,
  });
  final String text;
  final double size;
  final Color color;
  final Color outline;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontFamily: 'Fredoka', fontSize: size, height: 1.15);
    return Stack(
      children: [
        ExcludeSemantics(
          child: Text(
            text,
            textAlign: align,
            style: style.copyWith(
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = size * 0.2
                ..strokeJoin = StrokeJoin.round
                ..color = outline,
              shadows: [Shadow(color: outline, offset: Offset(0, size * 0.07))],
            ),
          ),
        ),
        Text(
          text,
          textAlign: align,
          style: style.copyWith(color: color),
        ),
      ],
    );
  }
}

/// Scales down while pressed. Every tappable thing in the game uses this.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    required this.onTap,
    this.label,
    this.selected,
    this.sound = Sfx.button,
  });
  final Widget child;
  final VoidCallback? onTap;
  final String? label;
  final bool? selected;
  final Sfx sound;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: on,
      selected: widget.selected,
      label: widget.label,
      excludeSemantics: widget.label != null,
      onTap: on ? _tap : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: on ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: on ? _tap : null,
        child: AnimatedScale(scale: _down ? 0.95 : 1, duration: Motion.press, curve: Motion.out, child: widget.child),
      ),
    );
  }

  void _tap() {
    AudioService.instance
      ..play(widget.sound)
      ..haptic();
    widget.onTap!();
  }
}

/// The 3D candy look: bright face on a darker lip.
BoxDecoration candy(Color color, {double radius = 22, double lip = 5}) => BoxDecoration(
  borderRadius: BorderRadius.circular(radius),
  gradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [lighten(color, 0.35), color, darken(color, 0.08)],
    stops: const [0, 0.5, 1],
  ),
  border: Border.all(color: lighten(color, 0.55), width: 2),
  boxShadow: [
    BoxShadow(color: darken(color, 0.45), offset: Offset(0, lip)),
    BoxShadow(color: const Color(0x55200A40), offset: Offset(0, lip + 5), blurRadius: 10),
  ],
);

class CandyButton extends StatelessWidget {
  const CandyButton({
    super.key,
    required this.text,
    required this.onTap,
    this.color = Palette.leaf,
    this.size = 22,
    this.icon,
    this.trailing,
    this.sound = Sfx.button,
  });
  final String text;
  final VoidCallback? onTap;
  final Color color;
  final double size;
  final IconData? icon;
  final Widget? trailing;
  final Sfx sound;

  @override
  Widget build(BuildContext context) {
    final c = onTap == null ? const Color(0xFFB9AEC6) : color;
    return Pressable(
      onTap: onTap,
      sound: sound,
      child: Container(
        margin: const EdgeInsets.only(bottom: 5),
        constraints: const BoxConstraints(minHeight: 50),
        padding: EdgeInsets.symmetric(horizontal: size, vertical: size * 0.45),
        decoration: candy(c),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, color: Colors.white, size: size * 1.25), SizedBox(width: size * 0.3)],
              GameText(text, size: size, outline: darken(c, 0.6)),
              if (trailing != null) ...[SizedBox(width: size * 0.4), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}

class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = Palette.sky,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    label: label,
    child: Container(
      width: 48,
      height: 48,
      margin: const EdgeInsets.only(bottom: 4),
      decoration: candy(color, radius: 17, lip: 4),
      child: Icon(
        icon,
        color: Colors.white,
        size: 27,
        shadows: [Shadow(color: darken(color, 0.6), offset: const Offset(0, 2))],
      ),
    ),
  );
}

/// Coin or star total in a dark capsule. The number rolls when it changes.
class Counter extends StatelessWidget {
  const Counter({super.key, required this.icon, required this.value, required this.label});
  final void Function(Canvas) icon;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    excludeSemantics: true,
    child: SizedBox(
      height: 40,
      child: Stack(
        alignment: AlignmentDirectional.centerStart,
        children: [
          Container(
            height: 32,
            margin: const EdgeInsetsDirectional.only(start: 16),
            padding: const EdgeInsetsDirectional.only(start: 28, end: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Palette.ink.withValues(alpha: 0.82),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0x66FFFFFF), width: 1.5),
            ),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: value.toDouble()),
              duration: const Duration(milliseconds: 600),
              curve: Motion.out,
              builder: (_, v, _) => Text(
                '${v.round()}',
                style: const TextStyle(
                  fontFamily: 'Fredoka',
                  fontSize: 18,
                  color: Colors.white,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          ArtIcon(icon, size: 40),
        ],
      ),
    ),
  );
}

/// Cream card with a coloured title ribbon.
class GamePanel extends StatelessWidget {
  const GamePanel({super.key, required this.title, required this.child, this.color = Palette.plum, this.onClose});
  final String title;
  final Widget child;
  final Color color;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.topCenter,
    children: [
      Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 28),
        padding: const EdgeInsets.fromLTRB(20, 48, 20, 22),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Palette.cream, Palette.creamDeep],
          ),
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: Colors.white, width: 4),
          boxShadow: const [
            BoxShadow(color: Color(0xFFD9A45B), offset: Offset(0, 6)),
            BoxShadow(color: Color(0x66200A40), offset: Offset(0, 16), blurRadius: 28),
          ],
        ),
        child: child,
      ),
      Container(
        constraints: const BoxConstraints(minHeight: 56, minWidth: 190, maxWidth: 270),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        decoration: candy(color, radius: 28),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: GameText(title, size: 27, outline: darken(color, 0.6)),
        ),
      ),
      if (onClose != null)
        PositionedDirectional(
          top: 14,
          end: -4,
          child: RoundButton(
            icon: Icons.close_rounded,
            label: Strings.of(context)('close'),
            color: Palette.poppy,
            onTap: onClose!,
          ),
        ),
    ],
  );
}

/// Shows [builder] as a centred modal that eases in and leaves faster.
Future<T?> showPanel<T>(BuildContext context, WidgetBuilder builder, {bool dismissible = true}) => showGeneralDialog<T>(
  context: context,
  barrierDismissible: dismissible,
  barrierLabel: Strings.of(context)('close'),
  barrierColor: const Color(0xA61D0B3B),
  transitionDuration: const Duration(milliseconds: 280),
  pageBuilder: (context, _, _) => PopScope(
    canPop: dismissible,
    child: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Material(
              type: MaterialType.transparency,
              child: Builder(builder: builder),
            ),
          ),
        ),
      ),
    ),
  ),
  transitionBuilder: (context, a, _, child) {
    final t = CurvedAnimation(parent: a, curve: Motion.out, reverseCurve: Curves.easeOut.flipped);
    if (MediaQuery.disableAnimationsOf(context)) return FadeTransition(opacity: t, child: child);
    return FadeTransition(
      opacity: t,
      child: ScaleTransition(scale: Tween(begin: 0.9, end: 1.0).animate(t), child: child),
    );
  },
);

/// Level and menu transition: a soft fade with a slight zoom.
Route<T> gameRoute<T>(Widget page) => PageRouteBuilder<T>(
  pageBuilder: (_, _, _) => page,
  transitionDuration: Motion.page,
  reverseTransitionDuration: const Duration(milliseconds: 220),
  transitionsBuilder: (context, a, _, child) {
    final t = CurvedAnimation(parent: a, curve: Motion.out);
    if (MediaQuery.disableAnimationsOf(context)) return FadeTransition(opacity: t, child: child);
    return FadeTransition(
      opacity: t,
      child: ScaleTransition(scale: Tween(begin: 1.06, end: 1.0).animate(t), child: child),
    );
  },
);

void Function(Canvas) boosterArt(BoosterType b) => switch (b) {
  BoosterType.hammer => PieceArt.hammer,
  BoosterType.rocket => rocketArt,
  BoosterType.bomb => PieceArt.bomb,
  BoosterType.rainbow => PieceArt.rainbow,
};

void rocketArt(Canvas c) => PieceArt.rocket(c, 0, vertical: false);
void chestArt(Canvas c) => PieceArt.chest(c);
void openChestArt(Canvas c) => PieceArt.chest(c, open: true);
void starArt(Canvas c) => PieceArt.star(c);
void starOffArt(Canvas c) => PieceArt.star(c, lit: false);

const bodyStyle = TextStyle(fontFamily: 'Nunito', fontSize: 16, height: 1.35, color: Palette.ink);

/// The contents of a reward as icons with amounts.
class RewardRow extends StatelessWidget {
  const RewardRow(this.reward, {super.key, this.size = 40});
  final Reward reward;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    Widget item(void Function(Canvas) art, String amount, String label) => Semantics(
      label: label,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ArtIcon(art, size: size),
          Text(
            amount,
            style: TextStyle(fontFamily: 'Fredoka', fontSize: size * 0.4, color: Palette.ink),
          ),
        ],
      ),
    );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: size * 0.3,
      runSpacing: 4,
      children: [
        item(PieceArt.coin, '${reward.coins}', s('coins', reward.coins)),
        for (final e in reward.boosters.entries) item(boosterArt(e.key), '×${e.value}', '${s(e.key.name)} ${e.value}'),
      ],
    );
  }
}

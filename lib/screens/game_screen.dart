import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../art/characters.dart';
import '../art/piece_art.dart';
import '../art/scenery.dart';
import '../game/board.dart';
import '../game/game_session.dart';
import '../l10n/strings.dart';
import '../main.dart';
import '../models/booster.dart';
import '../models/level.dart';
import '../services/audio_service.dart';
import '../theme/app_theme.dart';
import '../widgets/board_view.dart';
import '../widgets/common.dart';
import 'settings_panel.dart';

enum _After { next, again, home }

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.level, this.seed});
  final Level level;

  /// Fixed refills for tests; random otherwise.
  final int? seed;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  static const _moreMovesPrice = 100;

  late var _session = _newSession();
  var _boardKey = GlobalKey<BoardViewState>();
  BoosterType? _armed;
  Mood _mood = Mood.idle;
  Timer? _moodTimer;
  bool _panelOpen = false;
  bool _showTip = true;

  /// Coins earned, once the win has been saved.
  int? _banked;
  late final _lifecycle = AppLifecycleListener(onHide: _pause);

  GameSession _newSession() => GameSession(widget.level, seed: widget.seed ?? Random().nextInt(1 << 31));

  @override
  void initState() {
    super.initState();
    _lifecycle;
    AudioService.instance.setTrack(inGame: true);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _moodTimer?.cancel();
    super.dispose();
  }

  void _onMove(MoveResult res, BoosterType? used) {
    if (used != null) StoreScope.read(context).spendBooster(used);
    setState(() {
      _armed = null;
      _showTip = false;
      if (res.score >= 400) _mood = Mood.happy;
    });
    _moodTimer?.cancel();
    _moodTimer = Timer(const Duration(milliseconds: 1600), () => setState(() => _mood = Mood.idle));
  }

  void _onSettled() {
    if (_session.status == GameStatus.won) {
      _moodTimer?.cancel();
      setState(() => _mood = Mood.happy);
      if (_banked == null) {
        final bonus = _session.finale();
        // Saved before the bonus animation, so quitting now cannot lose the win.
        _banked = StoreScope.read(context).completeLevel(widget.level.id, _session.stars);
        if (bonus != null) return _boardKey.currentState!.play(bonus);
      }
      _celebrate();
    } else if (_session.status == GameStatus.lost) {
      _moodTimer?.cancel();
      setState(() => _mood = Mood.sad);
      _outOfMoves();
    }
  }

  // A panel must never open on top of another one.
  Future<T?> _panel<T>(WidgetBuilder builder) async {
    if (_panelOpen || !mounted) return null;
    _panelOpen = true;
    final result = await showPanel<T>(context, builder, dismissible: false);
    _panelOpen = false;
    return result;
  }

  Future<void> _celebrate() async {
    AudioService.instance.play(Sfx.win);
    final next = widget.level.id < levels.length;
    final choice = await _panel<_After>(
      (_) => _VictoryPanel(session: _session, stars: _session.stars, coins: _banked!, hasNext: next),
    );
    if (!mounted) return;
    switch (choice) {
      case _After.next:
        Navigator.of(context).pushReplacement(gameRoute<void>(GameScreen(level: levels[widget.level.id])));
      case _After.again:
        _restart();
      default:
        _leave();
    }
  }

  Future<void> _outOfMoves() async {
    AudioService.instance.play(Sfx.lose);
    final store = StoreScope.read(context);
    final choice = await _panel<String>((_) => _FailPanel(session: _session, price: _moreMovesPrice));
    if (!mounted) return;
    switch (choice) {
      case 'more':
        if (store.spendCoins(_moreMovesPrice)) {
          setState(() {
            _session.addMoves(5);
            _mood = Mood.idle;
          });
        }
      case 'retry':
        _restart();
      default:
        _leave();
    }
  }

  Future<void> _pause() async {
    if (_panelOpen || _session.status != GameStatus.playing) return;
    final choice = await _panel<String>((_) => const _PausePanel());
    if (!mounted) return;
    if (choice == 'restart') _restart();
    if (choice == 'quit') _leave();
  }

  void _restart() => setState(() {
    _session = _newSession();
    _boardKey = GlobalKey();
    _armed = null;
    _mood = Mood.idle;
    _banked = null;
  });

  void _leave() {
    AudioService.instance.setTrack(inGame: false);
    Navigator.of(context).pop();
  }

  Future<void> _pickBooster(BoosterType b) async {
    if (_session.status != GameStatus.playing) return;
    if (_armed == b) return setState(() => _armed = null);
    if (StoreScope.read(context).owned(b) == 0) {
      final bought = await _panel<bool>((_) => _BuyPanel(b));
      if (!(bought ?? false) || !mounted) return;
    }
    setState(() => _armed = b);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final level = widget.level;
    final tipKey = 'tip_${level.id}';
    final tip = _armed != null
        ? s('aim_${_armed!.name}')
        : (_showTip && Strings.table.containsKey(tipKey) ? s(tipKey) : null);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _pause();
      },
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            Scenery(level.world, horizon: 0.42),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                        child: Row(
                          children: [
                            RoundButton(icon: Icons.pause_rounded, label: s('paused'), onTap: _pause),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _ScoreBar(session: _session, title: s('level', level.id)),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                        child: _Hud(session: _session, mood: _mood),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                          child: Center(
                            child: BoardView(
                              key: _boardKey,
                              session: _session,
                              armed: _armed,
                              onMove: _onMove,
                              onSettled: _onSettled,
                            ),
                          ),
                        ),
                      ),
                      _TipBar(tip),
                      _BoosterBar(armed: _armed, onPick: _pickBooster),
                      const SizedBox(height: 10),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScoreBar extends StatelessWidget {
  const _ScoreBar({required this.session, required this.title});
  final GameSession session;
  final String title;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final l = session.level;
    final won = session.status == GameStatus.won;
    return Semantics(
      label: '$title, ${s('score')} ${session.score}',
      excludeSemantics: true,
      child: Column(
        children: [
          Row(
            children: [
              GameText(title, size: 19),
              const Spacer(),
              GameText('${session.score}', size: 19, color: const Color(0xFFFFF3A6)),
            ],
          ),
          const SizedBox(height: 2),
          SizedBox(
            height: 26,
            child: LayoutBuilder(
              builder: (context, box) {
                Widget star(double at, bool lit) => PositionedDirectional(
                  start: (box.maxWidth * at - 26).clamp(0, box.maxWidth - 26),
                  child: AnimatedScale(
                    scale: lit ? 1 : 0.85,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutBack,
                    child: ArtIcon(lit ? starArt : starOffArt, size: 26),
                  ),
                );
                return Stack(
                  alignment: AlignmentDirectional.centerStart,
                  children: [
                    Container(
                      height: 14,
                      decoration: BoxDecoration(
                        color: Palette.ink,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0x80FFFFFF), width: 1.5),
                      ),
                    ),
                    TweenAnimationBuilder<double>(
                      tween: Tween(end: session.starProgress),
                      duration: const Duration(milliseconds: 350),
                      curve: Motion.out,
                      builder: (_, v, _) => FractionallySizedBox(
                        widthFactor: v,
                        child: Container(
                          height: 10,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [Color(0xFFFFE36B), Color(0xFFFF9A1F)]),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                    ),
                    star(0.1, won),
                    star(l.star2 / l.star3, session.score >= l.star2),
                    star(1, session.score >= l.star3),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Hud extends StatelessWidget {
  const _Hud({required this.session, required this.mood});
  final GameSession session;
  final Mood mood;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final low = session.movesLeft <= 5 && session.status == GameStatus.playing;
    return Container(
      height: 84,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Palette.cream, Palette.creamDeep],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [
          BoxShadow(color: Color(0xFFD9A45B), offset: Offset(0, 4)),
          BoxShadow(color: Color(0x44200A40), offset: Offset(0, 8), blurRadius: 12),
        ],
      ),
      child: Row(
        children: [
          CharacterView(Cast.poppy, mood: mood, size: 74),
          const SizedBox(width: 6),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final g in session.level.goals.keys)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: _GoalChip(g, session.remaining[g]!),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Semantics(
            label: '${s('moves')} ${session.movesLeft}',
            liveRegion: low,
            excludeSemantics: true,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 70,
              height: 66,
              alignment: Alignment.center,
              decoration: candy(low ? Palette.poppy : Palette.plum, radius: 20, lip: 3),
              child: FittedBox(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      s('moves'),
                      style: const TextStyle(fontFamily: 'Fredoka', fontSize: 13, color: Colors.white),
                    ),
                    GameText('${session.movesLeft}', size: 32),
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

/// One objective. Pops when its number drops and ends as a tick.
class _GoalChip extends StatelessWidget {
  const _GoalChip(this.goal, this.left);
  final GoalType goal;
  final int left;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Semantics(
      label: '${s('g_${goal.name}')} $left',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TweenAnimationBuilder<double>(
            key: ValueKey(left),
            tween: Tween(begin: 1.18, end: 1),
            duration: const Duration(milliseconds: 260),
            curve: Motion.out,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: ArtIcon(goalArt[goal]!, size: 38),
          ),
          SizedBox(
            height: 24,
            child: left == 0
                ? const Icon(Icons.check_circle_rounded, color: Color(0xFF2B9A46), size: 24)
                : Text(
                    '$left',
                    style: const TextStyle(fontFamily: 'Fredoka', fontSize: 19, color: Palette.ink),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Stable painters, so icons are not repainted on every move.
final goalArt = {for (final g in GoalType.values) g: (Canvas c) => PieceArt.goal(c, g)};

class _TipBar extends StatelessWidget {
  const _TipBar(this.text);
  final String? text;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 46,
    child: AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      child: text == null
          ? const SizedBox.shrink()
          : Container(
              key: ValueKey(text),
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: const Color(0xE643215C), borderRadius: BorderRadius.circular(16)),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  text!,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: 'Nunito', fontSize: 14, height: 1.2, color: Colors.white),
                ),
              ),
            ),
    ),
  );
}

class _BoosterBar extends StatelessWidget {
  const _BoosterBar({required this.armed, required this.onPick});
  final BoosterType? armed;
  final void Function(BoosterType) onPick;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final store = StoreScope.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final b in BoosterType.values)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7),
              child: Pressable(
                label: '${s(b.name)}, ${store.owned(b)}',
                selected: armed == b,
                onTap: () => onPick(b),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 64,
                      height: 62,
                      alignment: Alignment.center,
                      margin: const EdgeInsets.only(bottom: 5),
                      decoration: candy(armed == b ? Palette.gold : const Color(0xFFB58CF0), radius: 20),
                      child: ArtIcon(boosterArt(b), size: 44),
                    ),
                    PositionedDirectional(
                      end: -5,
                      top: -6,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 26),
                        height: 26,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        decoration: BoxDecoration(
                          color: store.owned(b) == 0 ? const Color(0xFF1E8A3C) : Palette.ink,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: store.owned(b) == 0
                            ? const Icon(Icons.add_rounded, size: 16, color: Colors.white)
                            : Text(
                                '${store.owned(b)}',
                                style: const TextStyle(
                                  fontFamily: 'Fredoka',
                                  fontSize: 14,
                                  height: 1.1,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PausePanel extends StatelessWidget {
  const _PausePanel();

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return GamePanel(
      title: s('paused'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SoundSwitches(),
          const SizedBox(height: 14),
          CandyButton(text: s('resume'), icon: Icons.play_arrow_rounded, onTap: () => Navigator.pop(context)),
          const SizedBox(height: 10),
          CandyButton(
            text: s('restart'),
            icon: Icons.refresh_rounded,
            color: Palette.sky,
            onTap: () => Navigator.pop(context, 'restart'),
          ),
          const SizedBox(height: 10),
          CandyButton(
            text: s('quit'),
            icon: Icons.home_rounded,
            color: Palette.poppy,
            onTap: () => Navigator.pop(context, 'quit'),
          ),
        ],
      ),
    );
  }
}

class _FailPanel extends StatelessWidget {
  const _FailPanel({required this.session, required this.price});
  final GameSession session;
  final int price;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final coins = StoreScope.of(context).coins;
    return GamePanel(
      title: s('failed'),
      color: Palette.poppy,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: CharacterView(Cast.poppy, mood: Mood.sad, size: 120)),
          const SizedBox(height: 6),
          Text(s('failedHint'), textAlign: TextAlign.center, style: bodyStyle),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            children: [
              for (final e in session.remaining.entries)
                if (e.value > 0) _GoalChip(e.key, e.value),
            ],
          ),
          const SizedBox(height: 14),
          CandyButton(
            text: '${s('keepGoing')}  $price',
            trailing: const ArtIcon(PieceArt.coin, size: 26),
            onTap: coins >= price ? () => Navigator.pop(context, 'more') : null,
          ),
          const SizedBox(height: 10),
          CandyButton(
            text: s('retry'),
            icon: Icons.refresh_rounded,
            color: Palette.sky,
            onTap: () => Navigator.pop(context, 'retry'),
          ),
          const SizedBox(height: 10),
          CandyButton(
            text: s('home'),
            icon: Icons.home_rounded,
            color: Palette.plum,
            onTap: () => Navigator.pop(context, 'home'),
          ),
        ],
      ),
    );
  }
}

class _BuyPanel extends StatelessWidget {
  const _BuyPanel(this.booster);
  final BoosterType booster;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final store = StoreScope.of(context);
    final enough = store.coins >= booster.price;
    return GamePanel(
      title: s(booster.name),
      color: Palette.plum,
      onClose: () => Navigator.pop(context, false),
      child: Column(
        children: [
          ArtIcon(boosterArt(booster), size: 96),
          const SizedBox(height: 10),
          Counter(icon: PieceArt.coin, value: store.coins, label: s('coins', store.coins)),
          const SizedBox(height: 10),
          if (!enough) ...[
            Text(s('noCoins'), textAlign: TextAlign.center, style: bodyStyle),
            const SizedBox(height: 10),
          ],
          CandyButton(
            text: '${s('buy')}  ${booster.price}',
            trailing: const ArtIcon(PieceArt.coin, size: 26),
            sound: Sfx.coin,
            onTap: enough ? () => Navigator.pop(context, store.buyBooster(booster)) : null,
          ),
        ],
      ),
    );
  }
}

/// Stars land one by one while petals fall.
class _VictoryPanel extends StatefulWidget {
  const _VictoryPanel({required this.session, required this.stars, required this.coins, required this.hasNext});
  final GameSession session;
  final int stars, coins;
  final bool hasNext;

  @override
  State<_VictoryPanel> createState() => _VictoryPanelState();
}

class _VictoryPanelState extends State<_VictoryPanel> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  int _landed = 0;

  // Star i lands at this share of the animation.
  static double _landing(int i) => 0.16 + i * 0.13;

  @override
  void initState() {
    super.initState();
    _c
      ..addListener(() {
        while (_landed < widget.stars && _c.value >= _landing(_landed)) {
          _landed++;
          AudioService.instance
            ..play(Sfx.star)
            ..haptic(strong: true);
        }
      })
      ..forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final calm = MediaQuery.disableAnimationsOf(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        GamePanel(
          title: s('victory'),
          color: Palette.leaf,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                label: s('stars', widget.stars),
                child: SizedBox(
                  height: 104,
                  child: AnimatedBuilder(
                    animation: _c,
                    builder: (_, _) => FittedBox(
                      child: Row(
                        children: [
                          for (var i = 0; i < 3; i++)
                            Transform.translate(
                              offset: Offset(0, i == 1 ? -8 : 6),
                              child: Stack(
                                children: [
                                  ArtIcon(starOffArt, size: i == 1 ? 96 : 78),
                                  if (i < widget.stars) _flying(i, calm),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    CharacterView(Cast.buzzby, mood: Mood.happy, size: 70, phase: 0.5),
                    CharacterView(Cast.poppy, mood: Mood.happy, size: 112),
                    CharacterView(Cast.nibs, mood: Mood.happy, size: 74, phase: 0.9),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [
                    Text('${s('score')} ${widget.session.score}', style: bodyStyle.copyWith(fontSize: 20)),
                    const SizedBox(width: 18),
                    const ArtIcon(PieceArt.coin, size: 28),
                    const SizedBox(width: 4),
                    Text('+${widget.coins}', style: bodyStyle.copyWith(fontSize: 20)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (widget.hasNext) ...[
                CandyButton(
                  text: s('next'),
                  icon: Icons.play_arrow_rounded,
                  size: 24,
                  onTap: () => Navigator.pop(context, _After.next),
                ),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  Expanded(
                    child: CandyButton(
                      text: s('again'),
                      size: 17,
                      color: Palette.sky,
                      onTap: () => Navigator.pop(context, _After.again),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CandyButton(
                      text: s('home'),
                      size: 17,
                      color: Palette.plum,
                      onTap: () => Navigator.pop(context, _After.home),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (!calm)
          Positioned.fill(
            top: -60,
            child: IgnorePointer(
              child: RepaintBoundary(child: CustomPaint(painter: _PetalPainter(_c))),
            ),
          ),
      ],
    );
  }

  Widget _flying(int i, bool calm) {
    final t = Curves.easeOut.transform(((_c.value - _landing(i) + 0.1) / 0.1).clamp(0.0, 1.0));
    return Opacity(
      opacity: t,
      child: Transform.scale(
        scale: calm ? 1 : 1.9 - 0.9 * t,
        child: ArtIcon(starArt, size: i == 1 ? 96 : 78),
      ),
    );
  }
}

class _PetalPainter extends CustomPainter {
  _PetalPainter(this.c) : super(repaint: c);
  final Animation<double> c;

  @override
  void paint(Canvas canvas, Size size) {
    if (c.isCompleted) return;
    final rng = Random(4);
    for (var i = 0; i < 46; i++) {
      final delay = rng.nextDouble() * 0.45,
          x = rng.nextDouble(),
          spin = rng.nextDouble() * 8,
          color = Palette.cubes[rng.nextInt(6)];
      final t = ((c.value - delay) / 0.55).clamp(0.0, 1.0);
      if (t == 0 || t == 1) continue;
      canvas.save();
      canvas.translate(x * size.width + sin(t * 6 + spin) * 18, t * size.height);
      canvas.rotate(spin + t * 7);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 15, height: 9),
        Paint()..color = color.withValues(alpha: t > 0.8 ? (1 - t) / 0.2 : 1),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_PetalPainter old) => false;
}

import 'dart:math';

import 'package:flutter/material.dart';

import '../art/piece_art.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Static paint of the poppy that replaces the O in the logo.
void logoPoppy(Canvas c) {
  for (final (n, r, size, color) in [(6, 0.27, 0.2, const Color(0xFFD91F42)), (5, 0.2, 0.2, Palette.poppy)]) {
    for (var i = 0; i < n; i++) {
      final a = -pi / 2 + i * 2 * pi / n;
      final o = Offset(0.5 + cos(a) * r, 0.5 + sin(a) * r);
      c.drawCircle(o, size, Paint()..color = color);
      c.drawCircle(
        o,
        size,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.035
          ..color = Palette.ink,
      );
    }
  }
  c.drawCircle(const Offset(0.5, 0.5), 0.17, Paint()..color = Palette.ink);
  for (var i = 0; i < 8; i++) {
    final a = i * pi / 4;
    c.drawCircle(Offset(0.5 + cos(a) * 0.11, 0.5 + sin(a) * 0.11), 0.028, Paint()..color = Palette.gold);
  }
}

/// "POPPY BLAST ADVENTURE", with letters that bob in a slow wave.
class GameLogo extends StatefulWidget {
  const GameLogo({super.key, this.width = 320});
  final double width;

  @override
  State<GameLogo> createState() => _GameLogoState();
}

class _GameLogoState extends State<GameLogo> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _bob(int i, Widget child) => AnimatedBuilder(
    animation: _c,
    child: child,
    builder: (_, child) {
      final a = (_c.value * 2 - i * 0.09) * pi;
      return Transform.translate(
        offset: Offset(0, sin(a) * 3),
        child: Transform.rotate(angle: sin(a + 1) * 0.025, child: child),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    const top = [Palette.poppy, null, Palette.gold, Palette.leaf, Palette.sky];
    const word2 = 'BLAST';
    return Semantics(
      header: true,
      label: 'Poppy Blast Adventure',
      excludeSemantics: true,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(
          width: widget.width,
          child: FittedBox(
            child: RepaintBoundary(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < 5; i++)
                          _bob(
                            i,
                            top[i] == null
                                ? const Padding(
                                    padding: EdgeInsets.symmetric(horizontal: 2),
                                    child: ArtIcon(logoPoppy, size: 76),
                                  )
                                : Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 4),
                                    child: GameText('POPPY'[i], size: 84, color: lighten(top[i]!, 0.12)),
                                  ),
                          ),
                      ],
                    ),
                    Transform.translate(
                      offset: const Offset(0, -18),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < 5; i++)
                            _bob(
                              i + 3,
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: GameText(word2[i], size: 76, outline: const Color(0xFFB3123C)),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Transform.translate(
                      offset: const Offset(0, -22),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 4),
                        decoration: candy(Palette.plum, radius: 20),
                        child: const Text(
                          'ADVENTURE',
                          style: TextStyle(fontFamily: 'Fredoka', fontSize: 25, letterSpacing: 5, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

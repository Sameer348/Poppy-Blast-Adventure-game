import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../services/progress_store.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

Future<void> showSettings(BuildContext context) => showPanel(context, (_) => const SettingsPanel());

/// The three switches, shared by Settings and the pause menu.
class SoundSwitches extends StatelessWidget {
  const SoundSwitches({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final store = StoreScope.of(context);
    Widget row(IconData icon, String label, bool value, void Function(ProgressStore, bool) set) => MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Icon(icon, color: Palette.plum, size: 26),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: bodyStyle.copyWith(fontSize: 18))),
            Switch(
              value: value,
              activeTrackColor: Palette.leaf,
              onChanged: (v) {
                set(store, v);
                store.commit();
              },
            ),
          ],
        ),
      ),
    );
    return Column(
      children: [
        row(Icons.music_note_rounded, s('music'), store.music, (p, v) => p.music = v),
        row(Icons.volume_up_rounded, s('sound'), store.sound, (p, v) => p.sound = v),
        row(Icons.vibration_rounded, s('vibration'), store.vibration, (p, v) => p.vibration = v),
      ],
    );
  }
}

class SettingsPanel extends StatelessWidget {
  const SettingsPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return GamePanel(
      title: s('settings'),
      color: Palette.sky,
      onClose: () => Navigator.pop(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SoundSwitches(),
          const SizedBox(height: 18),
          CandyButton(text: s('reset'), color: Palette.poppy, size: 18, onTap: () => _askReset(context)),
          const SizedBox(height: 14),
          Text(
            s('privacy'),
            textAlign: TextAlign.center,
            style: bodyStyle.copyWith(fontSize: 14, color: Palette.inkSoft),
          ),
          TextButton(
            onPressed: () => showLicensePage(context: context, applicationName: 'Poppy Blast Adventure'),
            child: Text(s('licenses'), style: bodyStyle.copyWith(fontSize: 14, decoration: TextDecoration.underline)),
          ),
        ],
      ),
    );
  }

  Future<void> _askReset(BuildContext context) async {
    final store = StoreScope.read(context);
    final yes = await showPanel<bool>(context, (context) {
      final s = Strings.of(context);
      return GamePanel(
        title: s('reset'),
        color: Palette.poppy,
        child: Column(
          children: [
            Text(s('resetAsk'), textAlign: TextAlign.center, style: bodyStyle),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: CandyButton(text: s('cancel'), size: 18, onTap: () => Navigator.pop(context, false)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CandyButton(
                    text: s('erase'),
                    size: 18,
                    color: Palette.poppy,
                    onTap: () => Navigator.pop(context, true),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    });
    if (yes ?? false) store.reset();
  }
}

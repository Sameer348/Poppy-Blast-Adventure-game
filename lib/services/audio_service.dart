import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'progress_store.dart';

/// Sounds in assets/audio, all synthesised by tool/generate_audio.dart.
enum Sfx {
  button,
  pop0,
  pop1,
  pop2,
  pop3,
  nope,
  create,
  rocket,
  bomb,
  rainbow,
  hammer,
  wood,
  ice,
  stone,
  unlock,
  acorn,
  star,
  coin,
  chest,
  win,
  lose,
}

/// Sound effects, music and haptics. Does nothing until [init], so tests
/// never touch the audio plugin.
class AudioService {
  AudioService._();
  static final instance = AudioService._();

  ProgressStore? _store;
  final Map<Sfx, List<AudioPlayer>> _fx = {};
  final Map<Sfx, int> _next = {};
  final Map<Sfx, int> _lastMs = {};
  final _clock = Stopwatch()..start();
  AudioPlayer? _music;
  String? _loaded;
  String _track = 'music_menu';
  bool _foreground = true;
  Future<void> _musicJob = Future.value();

  Future<void> init(ProgressStore store) async {
    _store = store;
    store.addListener(_refreshMusic);
    try {
      // Respects the silent switch and never interrupts the player's own music.
      await AudioPlayer.global.setAudioContext(
        AudioContext(
          iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
          android: const AudioContextAndroid(
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.game,
            audioFocus: AndroidAudioFocus.none,
          ),
        ),
      );
      _refreshMusic();
      for (final s in Sfx.values) {
        final players = <AudioPlayer>[];
        for (var i = 0; i < 2; i++) {
          final p = AudioPlayer();
          await p.setPlayerMode(PlayerMode.lowLatency);
          await p.setReleaseMode(ReleaseMode.stop);
          await p.setSource(AssetSource('audio/${s.name}.wav'));
          players.add(p);
        }
        _fx[s] = players;
      }
    } catch (e) {
      // The game must still run on a device without working audio.
      debugPrint('Audio unavailable: $e');
    }
  }

  void play(Sfx s) {
    final players = _fx[s];
    if (players == null || !_foreground || !_store!.sound) return;
    // A blast sets off many copies at once; one every 45 ms is plenty.
    final now = _clock.elapsedMilliseconds;
    if (now - (_lastMs[s] ?? -1000) < 45) return;
    _lastMs[s] = now;
    final i = _next[s] ?? 0;
    _next[s] = (i + 1) % players.length;
    unawaited(players[i].stop().then((_) => players[i].resume()).catchError((_) {}));
  }

  void haptic({bool strong = false}) {
    if (!(_store?.vibration ?? false)) return;
    unawaited(strong ? HapticFeedback.mediumImpact() : HapticFeedback.lightImpact());
  }

  void setTrack({required bool inGame}) {
    _track = inGame ? 'music_game' : 'music_menu';
    _refreshMusic();
  }

  void setForeground(bool value) {
    _foreground = value;
    _refreshMusic();
  }

  // Runs one change at a time, so quick toggles always end in the right state.
  void _refreshMusic() {
    if (_store == null) return;
    _musicJob = _musicJob.then((_) => _applyMusic()).catchError((Object e) => debugPrint('Music unavailable: $e'));
  }

  Future<void> _applyMusic() async {
    if (!_foreground || !_store!.music) {
      await _music?.pause();
      return;
    }
    final m = _music ??= AudioPlayer();
    if (_loaded != _track) {
      final track = _track;
      await m.stop();
      await m.setReleaseMode(ReleaseMode.loop);
      await m.setVolume(0.45);
      await m.setSource(AssetSource('audio/$track.m4a'));
      _loaded = track;
    }
    if (m.state != PlayerState.playing) await m.resume();
  }
}

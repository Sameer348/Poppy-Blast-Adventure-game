// Synthesises every sound and both music loops from pure maths (no samples),
// so all audio is original. Run from the project root:
//   dart run tool/generate_audio.dart && sh tool/encode_music.sh
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

const sr = 44100;
final rng = Random(7);

void main() {
  Directory('assets/audio').createSync(recursive: true);
  _write('button', _pop(520, 0.09), level: 0.45);
  for (var i = 0; i < 4; i++) {
    _write('pop$i', _pop(420.0 * pow(2, i * 3 / 12), 0.16), level: 0.6);
  }
  _write('nope', _nope(), level: 0.4);
  _write('create', _notes([783.99, 1046.5, 1318.5], 0.05, 0.12), level: 0.5);
  _write('rocket', _whoosh(), level: 0.6);
  _write('bomb', _boom(), level: 0.85);
  _write(
    'rainbow',
    _notes(
      [
        for (var i = 0; i < 9; i++) 523.25 * pow(2, [0, 2, 4, 7, 9, 12, 14, 16, 19][i] / 12),
      ],
      0.045,
      0.25,
    ),
    level: 0.55,
  );
  _write('hammer', _thud(), level: 0.75);
  _write('wood', _crack(0.18, 240), level: 0.6);
  _write('ice', _ice(), level: 0.5);
  _write('stone', _crack(0.05, 90), level: 0.75);
  _write('unlock', _notes([1318.5, 1975.5], 0.07, 0.1), level: 0.5);
  _write('acorn', _notes([659.25, 783.99, 987.77, 1318.5], 0.06, 0.18), level: 0.5);
  _write('star', _notes([1046.5, 1567.98, 2093], 0.04, 0.3), level: 0.55);
  _write('coin', _notes([1567.98, 2093], 0.06, 0.12), level: 0.45);
  _write('chest', _notes([523.25, 659.25, 783.99, 1046.5, 1318.5, 1567.98], 0.07, 0.35), level: 0.6);
  _write('win', _win(), level: 0.7);
  _write('lose', _lose(), level: 0.55);
  _write('music_menu', _music(104, false), rate: 22050, level: 0.7);
  _write('music_game', _music(122, true), rate: 22050, level: 0.7);
}

Float64List _buf(double s, [int rate = sr]) => Float64List((s * rate).round());

/// Low-passed white noise, [k] = smoothing (smaller = darker).
Iterable<double> _noise(int n, double k) sync* {
  var lp = 0.0;
  for (var i = 0; i < n; i++) {
    lp += ((rng.nextDouble() * 2 - 1) - lp) * k;
    yield lp;
  }
}

void _bell(Float64List o, double start, double f, double amp, double decay) {
  const parts = [1.0, 2.0, 3.01, 4.17];
  const amps = [1.0, 0.32, 0.12, 0.06];
  final s0 = (start * sr).round();
  final n = min(o.length - s0, (decay * 6 * sr).round());
  for (var i = 0; i < n; i++) {
    final t = i / sr;
    var v = 0.0;
    for (var p = 0; p < parts.length; p++) {
      v += amps[p] * sin(2 * pi * f * parts[p] * t) * exp(-t / (decay / (1 + p * 0.7)));
    }
    o[s0 + i] += amp * v * min(1.0, t / 0.002);
  }
}

/// A bubbly pop: quick upward chirp with a click of air.
Float64List _pop(double f, double d) {
  final o = _buf(d);
  final nz = _noise(o.length, 0.5).toList();
  var ph = 0.0;
  for (var i = 0; i < o.length; i++) {
    final t = i / sr;
    ph += 2 * pi * f * (1 + 1.4 * t / d) / sr;
    o[i] = (sin(ph) + 0.25 * sin(2 * ph)) * exp(-t / (d / 4)) * min(1.0, t / 0.002) + 0.35 * nz[i] * exp(-t / 0.006);
  }
  return o;
}

Float64List _nope() {
  final o = _buf(0.2);
  for (var i = 0; i < o.length; i++) {
    final t = i / sr;
    final f = t < 0.09 ? 260.0 : 200.0;
    o[i] = (sin(2 * pi * f * t) + 0.3 * sin(2 * pi * f * 3 * t)) * exp(-(t % 0.09) / 0.04) * (1 - t / 0.2);
  }
  return o;
}

Float64List _notes(List<num> fs, double gap, double decay) {
  final o = _buf(fs.length * gap + decay * 5);
  for (var i = 0; i < fs.length; i++) {
    _bell(o, i * gap, fs[i].toDouble(), 0.4, decay);
  }
  return _fadeOut(o);
}

Float64List _whoosh() {
  const d = 0.5;
  final o = _buf(d);
  final nz = _noise(o.length, 0.35).toList();
  var ph = 0.0;
  for (var i = 0; i < o.length; i++) {
    final t = i / sr;
    ph += 2 * pi * (300 + 1500 * t / d) / sr;
    o[i] = sin(pi * pow(t / d, 0.5)) * (1.6 * nz[i] + 0.35 * sin(ph));
  }
  return o;
}

Float64List _boom() {
  final o = _buf(0.75);
  final nz = _noise(o.length, 0.1).toList();
  var ph = 0.0;
  for (var i = 0; i < o.length; i++) {
    final t = i / sr;
    ph += 2 * pi * (45 + 130 * exp(-t / 0.06)) / sr;
    o[i] = sin(ph) * exp(-t / 0.2) + 2.6 * nz[i] * exp(-t / 0.12);
  }
  return _fadeOut(o);
}

Float64List _thud() {
  final o = _buf(0.35);
  final nz = _noise(o.length, 0.4).toList();
  for (var i = 0; i < o.length; i++) {
    final t = i / sr;
    o[i] =
        sin(2 * pi * (150 - 160 * t) * t) * exp(-t / 0.07) +
        nz[i] * exp(-t / 0.02) +
        0.25 * sin(2 * pi * 1900 * t) * exp(-t / 0.03);
  }
  return o;
}

/// Something brittle breaking into a few pieces.
Float64List _crack(double brightness, double f) {
  final o = _buf(0.3);
  final nz = _noise(o.length, brightness).toList();
  for (final (at, amp) in [(0.0, 1.0), (0.05, 0.6), (0.11, 0.35)]) {
    for (var i = (at * sr).round(); i < o.length; i++) {
      final t = i / sr - at;
      o[i] += amp * (2.4 * nz[i] * exp(-t / 0.025) + 0.7 * sin(2 * pi * f * (1 + at) * t) * exp(-t / 0.04));
    }
  }
  return _fadeOut(o);
}

Float64List _ice() {
  final o = _buf(0.5);
  for (var k = 0; k < 7; k++) {
    _bell(o, k * 0.022, 2200 + rng.nextDouble() * 2600, 0.3, 0.05);
  }
  return _fadeOut(o);
}

/// Victory fanfare in C.
Float64List _win() {
  final o = _buf(2.6);
  for (final (t, f) in [
    (0.0, 523.25),
    (0.13, 523.25),
    (0.26, 523.25),
    (0.39, 698.46),
    (0.58, 659.25),
    (0.71, 783.99),
    (0.9, 1046.5),
  ]) {
    _bell(o, t, f, 0.45, 0.22);
    _bell(o, t, f / 2, 0.25, 0.2);
  }
  for (final f in [523.25, 659.25, 783.99, 1318.5]) {
    _bell(o, 0.92, f, 0.25, 0.5);
  }
  return _fadeOut(o);
}

Float64List _lose() {
  final o = _buf(1.6);
  for (final (t, f) in [(0.0, 392.0), (0.22, 369.99), (0.44, 349.23), (0.66, 293.66)]) {
    _bell(o, t, f, 0.45, t > 0.6 ? 0.35 : 0.16);
  }
  return _fadeOut(o);
}

/// Avoids a click at the end of a cut-off sound.
Float64List _fadeOut(Float64List o) {
  final n = min(o.length, (0.03 * sr).round());
  for (var i = 0; i < n; i++) {
    o[o.length - 1 - i] *= i / n;
  }
  return o;
}

/// Bouncy ukulele-and-glockenspiel loop, written circularly so it loops
/// without a seam. The game version is faster and adds a shaker.
Float64List _music(double bpm, bool game) {
  const rate = 22050;
  final beat = 60 / bpm;
  const bars = 16;
  final len = (bars * 4 * beat * rate).round();
  final o = Float64List(len);

  void tone(double start, double f, double amp, double decay, List<double> parts) {
    final s0 = (start * rate).round();
    for (var i = 0; i < (decay * 5 * rate).round(); i++) {
      final t = i / rate;
      var v = 0.0;
      for (var p = 0; p < parts.length; p++) {
        v += parts[p] * sin(2 * pi * f * (p + 1) * t) * exp(-t * (1 + p * 0.8) / decay);
      }
      o[(s0 + i) % len] += amp * v * min(1.0, t / 0.003);
    }
  }

  void shaker(double start, double amp) {
    final s0 = (start * rate).round();
    var last = 0.0;
    for (var i = 0; i < (0.05 * rate).round(); i++) {
      final n = rng.nextDouble() * 2 - 1;
      o[(s0 + i) % len] += amp * (n - last) * exp(-i / rate / 0.014);
      last = n;
    }
  }

  double hz(int midi) => 440.0 * pow(2, (midi - 69) / 12);
  // G - Em - C - D, then G - Bm - C - D.
  const chords = [
    [55, 59, 62],
    [52, 55, 59],
    [48, 52, 55],
    [50, 54, 57],
    [55, 59, 62],
    [47, 50, 54],
    [48, 52, 55],
    [50, 54, 57],
  ];
  // Melody per bar in eighth notes; 0 is a rest.
  const menu = [
    [79, 0, 83, 0, 86, 0, 83, 0],
    [79, 0, 76, 0, 79, 0, 0, 0],
    [76, 0, 79, 0, 84, 0, 83, 0],
    [81, 0, 78, 0, 74, 0, 0, 0],
    [79, 0, 83, 0, 86, 0, 88, 0],
    [86, 0, 83, 0, 78, 0, 0, 0],
    [84, 0, 83, 0, 81, 0, 79, 0],
    [81, 0, 0, 78, 79, 0, 0, 0],
  ];
  const play = [
    [79, 79, 0, 83, 0, 86, 83, 0],
    [76, 76, 0, 79, 0, 83, 79, 0],
    [84, 0, 83, 84, 0, 88, 84, 0],
    [86, 0, 81, 0, 78, 81, 0, 0],
    [79, 0, 86, 0, 91, 0, 86, 83],
    [78, 0, 83, 0, 86, 0, 83, 0],
    [84, 83, 81, 0, 79, 0, 76, 0],
    [78, 0, 81, 0, 86, 0, 0, 0],
  ];
  final melody = game ? play : menu;
  for (var bar = 0; bar < bars; bar++) {
    final t0 = bar * 4 * beat;
    final ch = chords[bar % 8];
    tone(t0, hz(ch[0] - 12), 0.34, 0.4, const [1, 0.35, 0.1]);
    tone(t0 + 2 * beat, hz(ch[2] - 12), 0.28, 0.4, const [1, 0.35, 0.1]);
    for (var e = 0; e < 8; e++) {
      final t = t0 + e * beat / 2;
      if (e.isOdd || (game && e % 4 == 2)) {
        for (var k = 0; k < 3; k++) {
          tone(t + k * 0.012, hz(ch[k] + 12), 0.075, 0.14, const [1, 0.6, 0.35, 0.2]);
        }
      }
      if (game) shaker(t, e.isOdd ? 0.05 : 0.025);
      final m = melody[bar % 8][e];
      if (m > 0) tone(t, hz(bar >= 8 && e == 0 ? m + 12 : m), 0.13, 0.3, const [1, 0.05, 0.22, 0.02, 0.05]);
    }
  }
  return o;
}

void _write(String name, Float64List data, {int rate = sr, double level = 0.9}) {
  var peak = 0.0;
  for (final v in data) {
    peak = max(peak, v.abs());
  }
  final gain = peak > 0 ? level / peak : 1.0;
  final dataLen = data.length * 2;
  final b = ByteData(44 + dataLen);
  void str(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      b.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  b.setUint32(4, 36 + dataLen, Endian.little);
  str(8, 'WAVEfmt ');
  b.setUint32(16, 16, Endian.little);
  b.setUint16(20, 1, Endian.little);
  b.setUint16(22, 1, Endian.little);
  b.setUint32(24, rate, Endian.little);
  b.setUint32(28, rate * 2, Endian.little);
  b.setUint16(32, 2, Endian.little);
  b.setUint16(34, 16, Endian.little);
  str(36, 'data');
  b.setUint32(40, dataLen, Endian.little);
  for (var i = 0; i < data.length; i++) {
    b.setInt16(44 + i * 2, (data[i] * gain * 32767).round().clamp(-32768, 32767), Endian.little);
  }
  File('assets/audio/$name.wav').writeAsBytesSync(b.buffer.asUint8List());
}

import 'dart:math' as math;

import '../data/settings.dart';
import 'biga_audio_handler.dart';

enum EqPreset { flat, bass, rock, pop, hipHop, afrobeats, jazz, classical, electronic, acoustic, vocal, warm, bright }

extension EqPresetX on EqPreset {
  String get label => switch (this) {
        EqPreset.flat => 'Flat',
        EqPreset.bass => 'Bass',
        EqPreset.rock => 'Rock',
        EqPreset.pop => 'Pop',
        EqPreset.hipHop => 'Hip-hop',
        EqPreset.afrobeats => 'Afrobeats',
        EqPreset.jazz => 'Jazz',
        EqPreset.classical => 'Classical',
        EqPreset.electronic => 'Electronic',
        EqPreset.acoustic => 'Acoustic',
        EqPreset.vocal => 'Vocal',
        EqPreset.warm => 'Warm',
        EqPreset.bright => 'Bright',
      };
}

/// Reference frequencies (Hz) for the preset tables below.
const _refHz = [31.0, 62.0, 125.0, 250.0, 500.0, 1000.0, 2000.0, 4000.0, 8000.0, 16000.0];

/// Gain (dB) at each reference frequency. Devices usually have five bands,
/// so each band reads the curve at its own center frequency.
const _presetTables = <EqPreset, List<double>>{
  EqPreset.flat: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
  EqPreset.bass: [6, 5.5, 4.5, 2.5, 0.5, 0, 0, 0, 0, 0],
  EqPreset.rock: [4.5, 3.5, 2, 0.5, -1, -0.5, 1, 2.5, 3.5, 4],
  EqPreset.pop: [-1, 0, 1.5, 3, 3.5, 2.5, 1, 0, -0.5, -1],
  EqPreset.hipHop: [5, 4.5, 2.5, 1, -1, -1, 0.5, 0, 1.5, 2.5],
  EqPreset.afrobeats: [4, 4, 2.5, 1, 0, 0.5, 1.5, 2, 2.5, 2],
  EqPreset.jazz: [3, 2, 1, 1.5, -1, -1, 0, 1, 2, 3],
  EqPreset.classical: [3, 2.5, 1.5, 0.5, 0, 0, 0, 1, 2, 2.5],
  EqPreset.electronic: [4.5, 4, 1.5, 0, -1.5, 1, 0.5, 1, 4, 4.5],
  EqPreset.acoustic: [3, 2.5, 2, 1, 1.5, 1.5, 2, 2.5, 2, 1.5],
  EqPreset.vocal: [-2, -2, -1, 0, 2, 3.5, 4, 3, 1, 0],
  EqPreset.warm: [3, 3, 2.5, 1.5, 0.5, 0, -0.5, -1, -1.5, -2],
  EqPreset.bright: [-1, -1, -0.5, 0, 0, 0.5, 1.5, 3, 4.5, 5],
};

double _curve(EqPreset preset, double hz) {
  final t = _presetTables[preset]!;
  final f = hz.clamp(_refHz.first, _refHz.last);
  for (var i = 0; i < _refHz.length - 1; i++) {
    if (f <= _refHz[i + 1]) {
      // Interpolate on a log-frequency scale, the way ears hear pitch.
      final a = math.log(_refHz[i]), b = math.log(_refHz[i + 1]);
      final k = (math.log(f) - a) / (b - a);
      return t[i] + (t[i + 1] - t[i]) * k;
    }
  }
  return t.last;
}

/// Gain for each band (by index) for [preset], given band center frequencies.
Map<int, double> presetGains(EqPreset preset, List<double> centers, double min, double max) => {
      for (var i = 0; i < centers.length; i++) i: _curve(preset, centers[i]).clamp(min, max).toDouble(),
    };

/// How much of the bass boost a band at [hz] receives: all of it up to
/// 100 Hz, fading to none at 400 Hz.
double bassWeight(double hz) {
  if (hz <= 100) return 1;
  if (hz >= 400) return 0;
  return 1 - math.log(hz / 100) / math.log(4);
}

/// Applies every saved sound setting. Safe to call before playback; effects
/// that need an audio session wait for one.
Future<void> applySound(BigaAudioHandler handler, Settings s) async {
  handler.setCrossfade(Duration(seconds: s.crossfadeSec));
  handler.setNormalize(s.normalize);
  await _guard(() => handler.setPlaybackSpeed(s.speed));
  await _guard(() => handler.setUserVolume(s.volume));
  await _guard(() => handler.setLoudnessBoost(s.loudnessBoost));
  await applyEqualizer(handler, s);
}

/// Equalizer bands plus bass boost.
Future<void> applyEqualizer(BigaAudioHandler handler, Settings s) => _guard(() async {
      final on = s.eqEnabled || s.bassBoost > 0;
      await handler.equalizer.setEnabled(on);
      if (!on) return;
      final p = await handler.equalizer.parameters;
      for (final band in p.bands) {
        final base = s.eqEnabled ? (s.eqGains[band.index] ?? 0) : 0.0;
        final g = base + s.bassBoost * bassWeight(band.centerFrequency);
        await band.setGain(g.clamp(p.minDecibels, p.maxDecibels).toDouble());
      }
    });

Future<void> _guard(Future<void> Function() f) async {
  try {
    await f();
  } catch (_) {
    // Some devices do not support audio effects. Playback continues unaffected.
  }
}

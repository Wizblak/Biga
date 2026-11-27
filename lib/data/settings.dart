import 'package:flutter/foundation.dart';

import '../core/motion.dart';
import 'storage.dart';

enum AccentMode { signature, artwork, materialYou }

extension AccentModeX on AccentMode {
  String get label => switch (this) {
        AccentMode.signature => 'Signature rose',
        AccentMode.artwork => 'Artwork colors',
        AccentMode.materialYou => 'Material You',
      };
  String get detail => switch (this) {
        AccentMode.signature => 'The Biga accent, always',
        AccentMode.artwork => 'Let every album light up the player',
        AccentMode.materialYou => 'Use your wallpaper colors where supported',
      };
}

enum AppearanceMode { dark, light, system }

extension AppearanceModeX on AppearanceMode {
  String get label => switch (this) {
        AppearanceMode.dark => 'Dark',
        AppearanceMode.light => 'Light',
        AppearanceMode.system => 'Match system',
      };
}

enum TextSize { small, standard, large }

extension TextSizeX on TextSize {
  double get scale => switch (this) {
        TextSize.small => 0.92,
        TextSize.standard => 1.0,
        TextSize.large => 1.1,
      };
  String get label => switch (this) {
        TextSize.small => 'Small',
        TextSize.standard => 'Standard',
        TextSize.large => 'Large',
      };
}

@immutable
class Settings {
  const Settings({
    this.accentMode = AccentMode.signature,
    this.amoled = false,
    this.motion = MotionLevel.balanced,
    this.textSize = TextSize.standard,
    this.haptics = true,
    this.autoLyrics = false,
    this.cleanTitles = true,
    this.eqEnabled = false,
    this.eqGains = const {},
    this.loudnessBoost = 0,
    this.appearance = AppearanceMode.dark,
    this.speed = 1.0,
    this.volume = 1.0,
    this.crossfadeSec = 0,
    this.normalize = false,
    this.bassBoost = 0,
    this.resumeLongTracks = true,
    this.eqPreset = '',
  });

  final AccentMode accentMode;
  final bool amoled;
  final MotionLevel motion;
  final TextSize textSize;
  final bool haptics;

  /// Sends title and artist to LRCLIB when the lyrics view opens. Off by default.
  final bool autoLyrics;
  final bool cleanTitles;
  final bool eqEnabled;

  /// Band index -> gain in dB.
  final Map<int, double> eqGains;

  /// Loudness enhancer target gain in dB (0 = off).
  final double loudnessBoost;

  final AppearanceMode appearance;

  /// Playback speed, 0.5 to 2.0.
  final double speed;

  /// In-app volume, 0 to 1, on top of the phone's volume.
  final double volume;

  /// Seconds to fade between songs (0 = off).
  final int crossfadeSec;

  /// Evens out loudness between songs.
  final bool normalize;

  /// Extra low-frequency gain in dB on top of the EQ curve.
  final double bassBoost;

  /// Remembers where you stopped in long tracks (audiobooks, podcasts).
  final bool resumeLongTracks;

  /// Name of the last applied preset, or '' after manual changes.
  final String eqPreset;

  Settings copyWith({
    AccentMode? accentMode,
    bool? amoled,
    MotionLevel? motion,
    TextSize? textSize,
    bool? haptics,
    bool? autoLyrics,
    bool? cleanTitles,
    bool? eqEnabled,
    Map<int, double>? eqGains,
    double? loudnessBoost,
    AppearanceMode? appearance,
    double? speed,
    double? volume,
    int? crossfadeSec,
    bool? normalize,
    double? bassBoost,
    bool? resumeLongTracks,
    String? eqPreset,
  }) =>
      Settings(
        accentMode: accentMode ?? this.accentMode,
        amoled: amoled ?? this.amoled,
        motion: motion ?? this.motion,
        textSize: textSize ?? this.textSize,
        haptics: haptics ?? this.haptics,
        autoLyrics: autoLyrics ?? this.autoLyrics,
        cleanTitles: cleanTitles ?? this.cleanTitles,
        eqEnabled: eqEnabled ?? this.eqEnabled,
        eqGains: eqGains ?? this.eqGains,
        loudnessBoost: loudnessBoost ?? this.loudnessBoost,
        appearance: appearance ?? this.appearance,
        speed: speed ?? this.speed,
        volume: volume ?? this.volume,
        crossfadeSec: crossfadeSec ?? this.crossfadeSec,
        normalize: normalize ?? this.normalize,
        bassBoost: bassBoost ?? this.bassBoost,
        resumeLongTracks: resumeLongTracks ?? this.resumeLongTracks,
        eqPreset: eqPreset ?? this.eqPreset,
      );

  Map<String, Object?> toMap() => {
        'accentMode': accentMode.name,
        'amoled': amoled,
        'motion': motion.name,
        'textSize': textSize.name,
        'haptics': haptics,
        'autoLyrics': autoLyrics,
        'cleanTitles': cleanTitles,
        'eqEnabled': eqEnabled,
        'eqGains': {for (final e in eqGains.entries) '${e.key}': e.value},
        'loudnessBoost': loudnessBoost,
        'appearance': appearance.name,
        'speed': speed,
        'volume': volume,
        'crossfadeSec': crossfadeSec,
        'normalize': normalize,
        'bassBoost': bassBoost,
        'resumeLongTracks': resumeLongTracks,
        'eqPreset': eqPreset,
      };

  factory Settings.fromMap(Map<dynamic, dynamic> m) {
    T pick<T extends Enum>(List<T> values, Object? name, T fallback) =>
        values.firstWhere((v) => v.name == name, orElse: () => fallback);
    final gains = <int, double>{};
    final rawGains = m['eqGains'];
    if (rawGains is Map) {
      rawGains.forEach((k, v) {
        final i = int.tryParse('$k');
        if (i != null && v is num) gains[i] = v.toDouble();
      });
    }
    return Settings(
      accentMode: pick(AccentMode.values, m['accentMode'], AccentMode.signature),
      amoled: m['amoled'] == true,
      motion: pick(MotionLevel.values, m['motion'], MotionLevel.balanced),
      textSize: pick(TextSize.values, m['textSize'], TextSize.standard),
      haptics: m['haptics'] != false,
      autoLyrics: m['autoLyrics'] == true,
      cleanTitles: m['cleanTitles'] != false,
      eqEnabled: m['eqEnabled'] == true,
      eqGains: gains,
      loudnessBoost: (m['loudnessBoost'] as num?)?.toDouble() ?? 0,
      appearance: pick(AppearanceMode.values, m['appearance'], AppearanceMode.dark),
      speed: ((m['speed'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 2.0),
      volume: ((m['volume'] as num?)?.toDouble() ?? 1.0).clamp(0.0, 1.0),
      crossfadeSec: ((m['crossfadeSec'] as num?)?.toInt() ?? 0).clamp(0, 12),
      normalize: m['normalize'] == true,
      bassBoost: ((m['bassBoost'] as num?)?.toDouble() ?? 0).clamp(0.0, 12.0),
      resumeLongTracks: m['resumeLongTracks'] != false,
      eqPreset: (m['eqPreset'] as String?) ?? '',
    );
  }

  static Settings load() {
    final raw = Boxes.get(Boxes.settings).get('settings');
    return raw is Map ? Settings.fromMap(raw) : const Settings();
  }

  Future<void> save() => Boxes.get(Boxes.settings).put('settings', toMap());
}

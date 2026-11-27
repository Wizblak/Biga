import 'package:hive_ce_flutter/hive_flutter.dart';

/// All persistent state lives in a handful of Hive boxes holding plain maps,
/// so no code generation or type adapters are needed.
abstract final class Boxes {
  static const library = 'library_v2';
  static const collections = 'collections_v2';
  static const stats = 'stats_v2';
  static const settings = 'settings_v2';
  static const lyrics = 'lyrics_v2';
  static const session = 'session_v2';

  /// Song id -> measured loudness (dB) for volume normalization.
  static const loudness = 'loudness_v1';

  /// Song id -> saved position (ms) for long tracks such as audiobooks.
  static const resume = 'resume_v1';

  static const all = [library, collections, stats, settings, lyrics, session, loudness, resume];

  static Future<void> open() async {
    await Hive.initFlutter('biga');
    for (final name in all) {
      try {
        await Hive.openBox<dynamic>(name);
      } catch (_) {
        // A corrupted box must never block launch. Start that box fresh.
        await Hive.deleteBoxFromDisk(name);
        await Hive.openBox<dynamic>(name);
      }
    }
  }

  static Box<dynamic> get(String name) => Hive.box<dynamic>(name);
}

import 'dart:convert';

import '../domain/models.dart';
import 'collections.dart';
import 'settings.dart';
import 'storage.dart';

class BackupException implements Exception {
  const BackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Backups hold playlists, favorites, play history, lyrics and preferences.
/// Audio files are never included.
abstract final class Backup {
  static const format = 'biga-backup';
  static const version = 2;
  static const maxBytes = 20 * 1024 * 1024;

  static String encode({
    required Collections collections,
    required Settings settings,
    required Map<String, Lyrics> lyrics,
    required List<Song> songs,
  }) {
    // Songs are matched on restore by id first, then by title + artist,
    // so a backup can move between phones.
    final keys = {for (final s in songs) s.id: '${s.title}\u0000${s.artist}'.toLowerCase()};
    return jsonEncode({
      'format': format,
      'version': version,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'collections': collections.toMap(),
      'settings': settings.toMap(),
      'lyrics': {for (final e in lyrics.entries) e.key: e.value.toMap()},
      'songKeys': keys,
    });
  }

  static ({Collections collections, Settings settings, Map<String, Lyrics> lyrics}) decode(
    String text, {
    required List<Song> songs,
  }) {
    if (text.length > maxBytes) throw const BackupException('Choose a backup smaller than 20 MB.');
    final Object? data;
    try {
      data = jsonDecode(text);
    } on FormatException {
      throw const BackupException('This backup could not be restored.');
    }
    if (data is! Map || data['format'] != format) {
      throw const BackupException('This backup could not be restored.');
    }
    final v = data['version'];
    if (v is! int || v > version) {
      throw const BackupException('This backup version is not supported.');
    }
    // Map old ids to ids on this device.
    final local = {for (final s in songs) '${s.title}\u0000${s.artist}'.toLowerCase(): s.id};
    final localIds = {for (final s in songs) s.id};
    final keys = (data['songKeys'] as Map?) ?? const {};
    String? mapId(String id) {
      if (localIds.contains(id)) return id;
      final k = keys[id];
      return k is String ? local[k] : null;
    }

    final rawCollections = Collections.fromMap((data['collections'] as Map?) ?? const {});
    Map<String, int> remap(Map<String, int> m) => {
      for (final e in m.entries)
        if (mapId(e.key) != null) mapId(e.key)!: e.value,
    };
    final collections = Collections(
      favorites: {
        for (final f in rawCollections.favorites)
          if (mapId(f) != null) mapId(f)!,
      }.toList(),
      playlists: [
        for (final p in rawCollections.playlists)
          p.copyWith(
            songIds: {
              for (final s in p.songIds)
                if (mapId(s) != null) mapId(s)!,
            }.toList(),
          ),
      ],
      playCounts: remap(rawCollections.playCounts),
      lastPlayed: remap(rawCollections.lastPlayed),
      bookmarks: {
        for (final e in rawCollections.bookmarks.entries)
          if (mapId(e.key) != null) mapId(e.key)!: e.value,
      },
    );
    final lyrics = <String, Lyrics>{};
    ((data['lyrics'] as Map?) ?? const {}).forEach((k, v) {
      final id = mapId('$k');
      if (id != null && v is Map) lyrics[id] = Lyrics.fromMap(v);
    });
    final settings = Settings.fromMap((data['settings'] as Map?) ?? const {});
    return (collections: collections, settings: settings, lyrics: lyrics);
  }

  static Map<String, Lyrics> allLyrics() {
    final box = Boxes.get(Boxes.lyrics);
    return {
      for (final k in box.keys)
        if (box.get(k) is Map) '$k': Lyrics.fromMap(box.get(k) as Map),
    };
  }

  static Future<void> writeLyrics(Map<String, Lyrics> lyrics) async {
    final box = Boxes.get(Boxes.lyrics);
    await box.putAll({for (final e in lyrics.entries) e.key: e.value.toMap()});
  }
}

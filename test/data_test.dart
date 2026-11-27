import 'dart:typed_data';

import 'package:biga/audio/biga_audio_handler.dart';
import 'package:biga/audio/sound.dart';
import 'package:biga/data/artwork.dart';
import 'package:biga/data/backup.dart';
import 'package:biga/data/collections.dart';
import 'package:biga/data/lyrics_service.dart';
import 'package:biga/data/settings.dart';
import 'package:biga/domain/lrc.dart';
import 'package:biga/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  group('Collections', () {
    test('favorites toggle, newest first', () {
      var c = const Collections();
      c = c.toggleFavorite('a').toggleFavorite('b');
      expect(c.favorites, ['b', 'a']);
      c = c.toggleFavorite('b');
      expect(c.favorites, ['a']);
    });

    test('play stats feed most played and recent', () {
      var c = const Collections();
      c = c
          .recordPlay('a', 1)
          .recordPlay('a', 2)
          .recordPlay('b', 5)
          .recordPlay('c', 3)
          .recordPlay('c', 4)
          .recordPlay('c', 6);
      expect(c.mostPlayedIds(), ['c', 'a']);
      expect(c.recentlyPlayedIds(), ['c', 'b', 'a']);
    });

    test('playlists add without duplicates and prune missing songs', () {
      var c = const Collections().upsertPlaylist(const Playlist(id: 'p', name: 'Mix', songIds: ['a'], createdMs: 0));
      c = c.addToPlaylist('p', ['a', 'b', 'c']);
      expect(c.playlists.single.songIds, ['a', 'b', 'c']);
      c = c.pruneTo({'a', 'c'});
      expect(c.playlists.single.songIds, ['a', 'c']);
      expect(c.deletePlaylist('p').playlists, isEmpty);
    });

    test('survives a map round trip', () {
      final c = const Collections(
        favorites: ['x'],
        playCounts: {'x': 3},
        lastPlayed: {'x': 9},
      ).upsertPlaylist(const Playlist(id: 'p', name: 'Mix', songIds: ['x'], createdMs: 1));
      final back = Collections.fromMap(c.toMap());
      expect(back.favorites, ['x']);
      expect(back.playCounts, {'x': 3});
      expect(back.playlists.single.name, 'Mix');
    });
  });

  group('Backup', () {
    final oldPhone = [song('ms:1', 'Paradise', artist: 'Coldplay'), song('ms:2', 'Yellow', artist: 'Coldplay')];
    final newPhone = [song('ms:77', 'Paradise', artist: 'Coldplay'), song('ms:2', 'Yellow', artist: 'Coldplay')];

    test('round trip remaps ids by title and artist', () {
      final text = Backup.encode(
        collections: const Collections(favorites: ['ms:1', 'ms:2'], playCounts: {'ms:1': 4}),
        settings: const Settings(amoled: true, textSize: TextSize.large),
        lyrics: {'ms:1': parseLrc('[00:01.00]hi')!},
        songs: oldPhone,
      );
      final r = Backup.decode(text, songs: newPhone);
      expect(r.collections.favorites, ['ms:77', 'ms:2']);
      expect(r.collections.playCounts, {'ms:77': 4});
      expect(r.settings.amoled, isTrue);
      expect(r.settings.textSize, TextSize.large);
      expect(r.lyrics.keys, ['ms:77']);
    });

    test('rejects other files', () {
      expect(() => Backup.decode('not json', songs: const []), throwsA(isA<BackupException>()));
      expect(() => Backup.decode('{"format":"other"}', songs: const []), throwsA(isA<BackupException>()));
      expect(
        () => Backup.decode('{"format":"biga-backup","version":99}', songs: const []),
        throwsA(isA<BackupException>()),
      );
    });
  });

  test('Settings default to privacy-friendly values and round trip', () {
    const s = Settings();
    expect(s.autoLyrics, isFalse);
    final back = Settings.fromMap(s.copyWith(eqEnabled: true, eqGains: {0: 3.5}).toMap());
    expect(back.eqEnabled, isTrue);
    expect(back.eqGains, {0: 3.5});
    expect(Settings.fromMap(const {'accentMode': 'nonsense'}).accentMode, AccentMode.signature);
  });

  group('lyricsFromLrclib', () {
    test('prefers synced lyrics', () {
      final l = lyricsFromLrclib({'syncedLyrics': '[00:02.00]Hello', 'plainLyrics': 'Hello'})!;
      expect(l.kind, LyricsKind.synced);
      expect(l.source, 'lrclib');
    });
    test('falls back to plain and marks instrumentals', () {
      expect(lyricsFromLrclib({'plainLyrics': 'a\nb'})!.kind, LyricsKind.plain);
      expect(lyricsFromLrclib({'instrumental': true})!.kind, LyricsKind.instrumental);
      expect(lyricsFromLrclib({}), isNull);
    });
  });

  group('pickAccent', () {
    Uint8List fill(int r, int g, int b) {
      final data = Uint8List(24 * 24 * 4);
      for (var i = 0; i < data.length; i += 4) {
        data[i] = r;
        data[i + 1] = g;
        data[i + 2] = b;
        data[i + 3] = 255;
      }
      return data;
    }

    test('finds a light accent from a vivid image', () {
      final c = pickAccent(fill(200, 40, 40))!;
      expect(c.computeLuminance(), greaterThan(0.3));
    });
    test('ignores grey images', () {
      expect(pickAccent(fill(120, 120, 120)), isNull);
    });
  });

  test('presetGains stay in range and flat is zero', () {
    const centers = [60.0, 230.0, 910.0, 3600.0, 14000.0];
    expect(presetGains(EqPreset.flat, centers, -15, 15).values, everyElement(0));
    final bass = presetGains(EqPreset.bass, centers, -3, 3);
    expect(bass[0], 3);
    expect(bass.values, everyElement(inInclusiveRange(-3, 3)));
  });

  test('presets differ and bass boost only lifts lows', () {
    const centers = [60.0, 230.0, 910.0, 3600.0, 14000.0];
    final rock = presetGains(EqPreset.rock, centers, -15, 15);
    final classical = presetGains(EqPreset.classical, centers, -15, 15);
    expect(rock, isNot(equals(classical)));
    expect(EqPreset.values.length, greaterThanOrEqualTo(12));
    expect(bassWeight(60), 1);
    expect(bassWeight(200), inExclusiveRange(0, 1));
    expect(bassWeight(1000), 0);
  });

  test('normalization gain cuts loud songs and lifts quiet ones, within limits', () {
    expect(normalizationGain(-8), -6);
    expect(normalizationGain(-20), 6);
    expect(normalizationGain(-40), 6);
    expect(normalizationGain(0), -10);
  });

  group('fadeFactor', () {
    test('off when crossfade is zero', () {
      expect(fadeFactor(positionMs: 99000, durationMs: 100000, fadeMs: 0, continues: true, fadeIn: false), 1);
    });
    test('fades out near the end only when another song follows', () {
      final mid = fadeFactor(positionMs: 97000, durationMs: 100000, fadeMs: 6000, continues: true, fadeIn: false);
      expect(mid, inExclusiveRange(0, 1));
      expect(fadeFactor(positionMs: 97000, durationMs: 100000, fadeMs: 6000, continues: false, fadeIn: false), 1);
      expect(fadeFactor(positionMs: 50000, durationMs: 100000, fadeMs: 6000, continues: true, fadeIn: false), 1);
    });
    test('fades in after a transition', () {
      expect(fadeFactor(positionMs: 0, durationMs: 100000, fadeMs: 6000, continues: true, fadeIn: true), 0);
      final rising = fadeFactor(positionMs: 3000, durationMs: 100000, fadeMs: 6000, continues: true, fadeIn: true);
      expect(rising, inExclusiveRange(0, 1));
    });
  });

  group('bookmarks', () {
    test('sorted by position, removable, pruned and backed up', () {
      var c = const Collections()
          .addBookmark('ms:1', const Bookmark(positionMs: 90000, label: 'Chapter 2', createdMs: 2))
          .addBookmark('ms:1', const Bookmark(positionMs: 10000, label: 'Intro', createdMs: 1));
      expect(c.bookmarksFor('ms:1').map((b) => b.label), ['Intro', 'Chapter 2']);
      expect(Collections.fromMap(c.toMap()).bookmarksFor('ms:1').length, 2);

      final text = Backup.encode(
        collections: c,
        settings: const Settings(),
        lyrics: const {},
        songs: [song('ms:1', 'Book', artist: 'Reader')],
      );
      final r = Backup.decode(text, songs: [song('ms:9', 'Book', artist: 'Reader')]);
      expect(r.collections.bookmarksFor('ms:9').length, 2);

      c = c.removeBookmark('ms:1', 1);
      expect(c.bookmarksFor('ms:1').single.label, 'Chapter 2');
      expect(c.pruneTo({'other'}).bookmarks, isEmpty);
    });
  });

  test('new settings round trip and clamp', () {
    const s = Settings(
      appearance: AppearanceMode.light,
      speed: 1.5,
      volume: 0.7,
      crossfadeSec: 6,
      normalize: true,
      bassBoost: 4,
    );
    final back = Settings.fromMap(s.toMap());
    expect(back.appearance, AppearanceMode.light);
    expect(back.speed, 1.5);
    expect(back.volume, 0.7);
    expect(back.crossfadeSec, 6);
    expect(back.normalize, isTrue);
    expect(back.bassBoost, 4);
    expect(Settings.fromMap(const {'speed': 9}).speed, 2.0);
    expect(const Settings().appearance, AppearanceMode.dark);
  });
}

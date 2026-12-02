import 'dart:io';

import 'package:biga/data/backup.dart';
import 'package:biga/data/collections.dart';
import 'package:biga/data/library_repository.dart';
import 'package:biga/data/settings.dart';
import 'package:biga/data/storage.dart';
import 'package:biga/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';

import 'helpers.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('biga_cache_test');
    Hive.init(dir.path);
    for (final b in Boxes.all) {
      await Hive.openBox<dynamic>(b);
    }
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  test('imported files survive a restart without music access', () async {
    // Music access was declined, so the device was never scanned.
    const imported = Song(
      id: 'file:abc',
      uri: 'file:///data/music/a.mp3',
      title: 'Imported',
      artist: 'Me',
      album: 'Mine',
      albumId: '',
      durationMs: 60000,
      dateAddedMs: 1,
      trackNumber: 0,
      year: 0,
      path: '/data/music/a.mp3',
      source: SongSource.imported,
    );
    await Boxes.get(Boxes.library).put('imported', [imported.toMap()]);
    final cached = LibraryRepository().cached();
    expect(cached.map((s) => s.id), ['file:abc']);
  });

  test('cached library skips hidden songs and duplicates', () async {
    final a = song('ms:1', 'A');
    final b = song('ms:2', 'B');
    final box = Boxes.get(Boxes.library);
    await box.put('songs', [a.toMap(), b.toMap(), a.toMap()]);
    await box.put('hidden', ['ms:2']);
    expect(LibraryRepository().cached().map((s) => s.id), ['ms:1']);
  });

  test('backup restore never duplicates favorites or playlist songs', () {
    final old = [song('ms:1', 'Paradise', artist: 'Coldplay'), song('ms:9', 'Paradise', artist: 'Coldplay')];
    final text = Backup.encode(
      collections: const Collections(
        favorites: ['ms:1', 'ms:9'],
        playlists: [
          Playlist(id: 'p', name: 'Mix', songIds: ['ms:1', 'ms:9'], createdMs: 0),
        ],
      ),
      settings: const Settings(),
      lyrics: const {},
      songs: old,
    );
    // On the new phone both old copies match the same song.
    final r = Backup.decode(text, songs: [song('ms:5', 'Paradise', artist: 'Coldplay')]);
    expect(r.collections.favorites, ['ms:5']);
    expect(r.collections.playlists.single.songIds, ['ms:5']);
  });
}

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/models.dart';
import '../domain/title_cleaner.dart';
import 'media_store.dart';
import 'storage.dart';

/// Audio formats Biga accepts.
const supportedExtensions = {'mp3', 'flac', 'wav', 'aac', 'm4a', 'ogg', 'opus', 'oga'};

bool isSupportedAudio(String name) {
  final dot = name.lastIndexOf('.');
  if (dot < 0) return false;
  return supportedExtensions.contains(name.substring(dot + 1).toLowerCase());
}

/// Builds a [Song] from a MediaStore row, cleaning file-name titles.
Song songFromRow(Map<dynamic, dynamic> r) {
  final rawTitle = (r['title'] as String?)?.trim();
  final displayName = (r['displayName'] as String?) ?? rawTitle ?? 'Untitled';
  final rawArtist = r['artist'] as String?;
  final hasArtist = !isUnknownTag(rawArtist);
  // MediaStore falls back to the file name when a file has no title tag.
  final titleLooksLikeFile =
      rawTitle == null || rawTitle.isEmpty || rawTitle.contains('_') || displayName.startsWith(rawTitle);
  final cleaned = cleanTitle(titleLooksLikeFile ? displayName : rawTitle, hasArtistTag: hasArtist);
  final rawAlbum = (r['album'] as String?)?.trim();
  final album = isUnknownTag(rawAlbum) ? Song.unknownAlbum : rawAlbum!;
  return Song(
    id: 'ms:${r['id']}',
    uri: r['uri'] as String,
    title: cleaned.title,
    artist: hasArtist ? rawArtist!.trim() : (cleaned.artist ?? Song.unknownArtist),
    album: album,
    albumId: '${r['albumId'] ?? ''}',
    durationMs: (r['durationMs'] as num?)?.toInt() ?? 0,
    dateAddedMs: (r['dateAddedMs'] as num?)?.toInt() ?? 0,
    trackNumber: ((r['track'] as num?)?.toInt() ?? 0) % 1000,
    year: (r['year'] as num?)?.toInt() ?? 0,
    path: r['path'] as String?,
    mimeType: r['mime'] as String?,
    genre: cleanGenre(r['genre'] as String?),
  );
}

class LibraryRepository {
  LibraryRepository({MediaStoreBridge media = const MediaStoreBridge()})
    : _media = media; // ignore: prefer_initializing_formals

  final MediaStoreBridge _media;

  /// Songs saved from the last scan plus imported files, for instant startup.
  /// Imported files are added even when the device was never scanned (music
  /// access declined), so they survive a restart.
  List<Song> cached() {
    final box = Boxes.get(Boxes.library);
    final raw = box.get('songs') as List? ?? const [];
    final hidden = hiddenIds();
    final songs = <Song>[];
    final seen = <String>{};
    for (final m in raw) {
      if (m is! Map) continue;
      final s = Song.fromMap(m);
      if (hidden.contains(s.id) || !seen.add(s.id)) continue;
      songs.add(s);
    }
    for (final s in _imported()) {
      if (hidden.contains(s.id) || !seen.add(s.id)) continue;
      songs.add(s);
    }
    return songs;
  }

  bool get hasScanned => Boxes.get(Boxes.library).get('scanned') == true;

  Set<String> hiddenIds() => Set<String>.from(Boxes.get(Boxes.library).get('hidden') as List? ?? const []);

  Future<void> hide(Iterable<String> ids) async {
    final box = Boxes.get(Boxes.library);
    await box.put('hidden', {...hiddenIds(), ...ids}.toList());
  }

  List<Song> _imported() {
    final raw = Boxes.get(Boxes.library).get('imported') as List?;
    return [for (final m in raw ?? const []) Song.fromMap(m as Map)];
  }

  /// Scans the device and merges imported files. Removes hidden songs.
  Future<List<Song>> scan() async {
    final rows = await _media.querySongs();
    final device = <Song>[];
    for (final r in rows) {
      final name = (r['displayName'] as String?) ?? '';
      if (name.isNotEmpty && !isSupportedAudio(name)) continue;
      device.add(songFromRow(r));
    }
    final imported = [
      for (final s in _imported())
        if (s.path != null && File(s.path!).existsSync()) s,
    ];
    final hidden = hiddenIds();
    final all = [
      for (final s in [...device, ...imported])
        if (!hidden.contains(s.id)) s,
    ];
    await _save(all, imported);
    return all;
  }

  Future<void> _save(List<Song> all, List<Song> imported) async {
    final box = Boxes.get(Boxes.library);
    await box.put('songs', [for (final s in all) s.toMap()]);
    await box.put('imported', [for (final s in imported) s.toMap()]);
    await box.put('scanned', true);
  }

  /// Copies picked files into Biga's own folder so they keep working after the
  /// picker's cache is cleared. Returns the new songs.
  Future<List<Song>> importFiles(List<PlatformFile> files) async {
    final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/music');
    await dir.create(recursive: true);
    final existing = _imported();
    final added = <Song>[];
    for (final file in files) {
      final name = file.name;
      if (!isSupportedAudio(name)) continue;
      final length = await file.length() ?? 0;
      final hash = sha1.convert('$length:$name'.codeUnits).toString().substring(0, 16);
      final id = 'file:$hash';
      if (existing.any((s) => s.id == id) || added.any((s) => s.id == id)) continue;
      final safeName = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      final dest = File('${dir.path}/$hash-$safeName');
      if (!dest.existsSync()) {
        final sink = dest.openWrite();
        try {
          await sink.addStream(file.readAsByteStream());
        } finally {
          await sink.close();
        }
      }
      final tags = await _media.readTags(dest.path) ?? const {};
      final rawArtist = tags['artist'] as String?;
      final hasArtist = !isUnknownTag(rawArtist);
      final rawTitle = tags['title'] as String?;
      final cleaned = cleanTitle(
        (rawTitle == null || rawTitle.trim().isEmpty) ? name : rawTitle,
        hasArtistTag: hasArtist,
      );
      final album = tags['album'] as String?;
      added.add(
        Song(
          id: id,
          uri: Uri.file(dest.path).toString(),
          title: cleaned.title,
          artist: hasArtist ? rawArtist!.trim() : (cleaned.artist ?? Song.unknownArtist),
          album: isUnknownTag(album) ? Song.unknownAlbum : album!.trim(),
          albumId: '',
          durationMs: (tags['durationMs'] as num?)?.toInt() ?? 0,
          dateAddedMs: DateTime.now().millisecondsSinceEpoch,
          trackNumber: ((tags['track'] as num?)?.toInt() ?? 0) % 1000,
          year: (tags['year'] as num?)?.toInt() ?? 0,
          path: dest.path,
          source: SongSource.imported,
          genre: cleanGenre(tags['genre'] as String?),
        ),
      );
    }
    if (added.isNotEmpty) {
      await Boxes.get(Boxes.library).put('imported', [
        for (final s in [...existing, ...added]) s.toMap(),
      ]);
    }
    return added;
  }

  /// Deletes an imported file's private copy. Device files are never touched.
  Future<void> removeImported(Song song) async {
    if (song.source != SongSource.imported) return;
    final rest = [
      for (final s in _imported())
        if (s.id != song.id) s,
    ];
    await Boxes.get(Boxes.library).put('imported', [for (final s in rest) s.toMap()]);
    final p = song.path;
    if (p != null) {
      final f = File(p);
      if (f.existsSync()) await f.delete();
    }
  }

  Future<void> restoreHidden() => Boxes.get(Boxes.library).put('hidden', <String>[]);
}

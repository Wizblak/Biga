import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../domain/lrc.dart';
import '../domain/models.dart';
import 'storage.dart';

sealed class LyricsResult {
  const LyricsResult();
}

class LyricsFound extends LyricsResult {
  const LyricsFound(this.lyrics);
  final Lyrics lyrics;
}

class LyricsMissing extends LyricsResult {
  const LyricsMissing(this.reason);
  final LyricsMissingReason reason;
}

enum LyricsMissingReason { notFound, incompleteTags, offline, busy, disabled }

class LyricsImportException implements Exception {
  const LyricsImportException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Imported lyrics always win over downloaded ones. Downloads are cached so
/// they work offline afterwards.
class LyricsService {
  LyricsService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const _host = 'lrclib.net';
  static const _userAgent = 'Biga/2.1.0 (Android music player)';
  static const maxLrcBytes = 2 * 1024 * 1024;

  Lyrics? cached(String songId) {
    final raw = Boxes.get(Boxes.lyrics).get(songId);
    return raw is Map ? Lyrics.fromMap(raw) : null;
  }

  Future<void> _store(String songId, Lyrics l) => Boxes.get(Boxes.lyrics).put(songId, l.toMap());

  Future<void> clear(String songId) => Boxes.get(Boxes.lyrics).delete(songId);

  /// Imports an `.lrc` file for [songId].
  Future<Lyrics> importLrc(String songId, File file) async {
    final size = await file.length();
    if (size > maxLrcBytes) {
      throw const LyricsImportException('Choose an LRC file smaller than 2 MB.');
    }
    final text = utf8.decode(await file.readAsBytes(), allowMalformed: true);
    final parsed = parseLrc(text);
    if (parsed == null) {
      throw const LyricsImportException(
          'This file has no timed lyrics. Use lines like [00:12.50]Your lyric.');
    }
    await _store(songId, parsed);
    return parsed;
  }

  Future<LyricsResult> lookup(Song song, {required bool allowNetwork}) async {
    final hit = cached(song.id);
    if (hit != null) return LyricsFound(hit);
    if (!allowNetwork) return const LyricsMissing(LyricsMissingReason.disabled);
    if (!song.hasKnownArtist || song.title.trim().isEmpty) {
      return const LyricsMissing(LyricsMissingReason.incompleteTags);
    }
    final params = {
      'track_name': song.title,
      'artist_name': song.artist,
      if (song.album != Song.unknownAlbum) 'album_name': song.album,
      if (song.durationMs > 0) 'duration': '${(song.durationMs / 1000).round()}',
    };
    try {
      var res = await _get(Uri.https(_host, '/api/get', params));
      if (res.statusCode == 404) {
        // Retry without album and duration, which are often slightly off.
        res = await _get(Uri.https(_host, '/api/get',
            {'track_name': song.title, 'artist_name': song.artist}));
      }
      if (res.statusCode == 404) return const LyricsMissing(LyricsMissingReason.notFound);
      if (res.statusCode == 429 || res.statusCode >= 500) {
        return const LyricsMissing(LyricsMissingReason.busy);
      }
      if (res.statusCode != 200) return const LyricsMissing(LyricsMissingReason.notFound);
      if (res.bodyBytes.length > maxLrcBytes) {
        return const LyricsMissing(LyricsMissingReason.notFound);
      }
      final body = jsonDecode(utf8.decode(res.bodyBytes));
      if (body is! Map) return const LyricsMissing(LyricsMissingReason.notFound);
      final lyrics = lyricsFromLrclib(body);
      if (lyrics == null) return const LyricsMissing(LyricsMissingReason.notFound);
      await _store(song.id, lyrics);
      return LyricsFound(lyrics);
    } on SocketException {
      return const LyricsMissing(LyricsMissingReason.offline);
    } on http.ClientException {
      return const LyricsMissing(LyricsMissingReason.offline);
    } on FormatException {
      return const LyricsMissing(LyricsMissingReason.notFound);
    }
  }

  Future<http.Response> _get(Uri uri) =>
      _client.get(uri, headers: {'User-Agent': _userAgent}).timeout(const Duration(seconds: 12));
}

/// Maps an LRCLIB record to [Lyrics]. Exposed for tests.
Lyrics? lyricsFromLrclib(Map<dynamic, dynamic> body) {
  if (body['instrumental'] == true) {
    return const Lyrics(kind: LyricsKind.instrumental, lines: [], source: 'lrclib');
  }
  final synced = body['syncedLyrics'];
  if (synced is String && synced.trim().isNotEmpty) {
    final parsed = parseLrc(synced, source: 'lrclib');
    if (parsed != null) return parsed;
  }
  final plain = body['plainLyrics'];
  if (plain is String && plain.trim().isNotEmpty) return plainLyrics(plain);
  return null;
}

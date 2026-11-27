import 'package:flutter/foundation.dart';

/// Where a song's audio lives.
enum SongSource { device, imported }

@immutable
class Song {
  const Song({
    required this.id,
    required this.uri,
    required this.title,
    required this.artist,
    required this.album,
    required this.albumId,
    required this.durationMs,
    required this.dateAddedMs,
    this.trackNumber = 0,
    this.year = 0,
    this.path,
    this.source = SongSource.device,
    this.mimeType,
    this.genre = '',
  });

  /// Stable id. Device songs use `ms:<MediaStore id>`, imported files `file:<hash>`.
  final String id;

  /// Playable URI: a `content://` URI for device songs or a `file://` URI.
  final String uri;
  final String title;
  final String artist;
  final String album;
  final String albumId;
  final int durationMs;
  final int dateAddedMs;
  final int trackNumber;
  final int year;
  final String? path;
  final SongSource source;
  final String? mimeType;

  /// Cleaned genre name, or empty when the file has none.
  final String genre;

  Duration get duration => Duration(milliseconds: durationMs);

  bool get hasKnownArtist => artist != unknownArtist;

  static const unknownArtist = 'Unknown artist';
  static const unknownAlbum = 'Unknown album';

  Map<String, Object?> toMap() => {
        'id': id,
        'uri': uri,
        'title': title,
        'artist': artist,
        'album': album,
        'albumId': albumId,
        'durationMs': durationMs,
        'dateAddedMs': dateAddedMs,
        'trackNumber': trackNumber,
        'year': year,
        'path': path,
        'source': source.name,
        'mimeType': mimeType,
        'genre': genre,
      };

  factory Song.fromMap(Map<dynamic, dynamic> m) => Song(
        id: m['id'] as String,
        uri: m['uri'] as String,
        title: (m['title'] as String?) ?? 'Untitled',
        artist: (m['artist'] as String?) ?? unknownArtist,
        album: (m['album'] as String?) ?? unknownAlbum,
        albumId: (m['albumId'] as String?) ?? '',
        durationMs: (m['durationMs'] as num?)?.toInt() ?? 0,
        dateAddedMs: (m['dateAddedMs'] as num?)?.toInt() ?? 0,
        trackNumber: (m['trackNumber'] as num?)?.toInt() ?? 0,
        year: (m['year'] as num?)?.toInt() ?? 0,
        path: m['path'] as String?,
        source: m['source'] == 'imported' ? SongSource.imported : SongSource.device,
        mimeType: m['mimeType'] as String?,
        genre: (m['genre'] as String?) ?? '',
      );

  @override
  bool operator ==(Object other) => other is Song && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// A saved spot in a track, for podcasts, audiobooks and long mixes.
@immutable
class Bookmark {
  const Bookmark({required this.positionMs, required this.label, required this.createdMs});
  final int positionMs;
  final String label;
  final int createdMs;

  Duration get position => Duration(milliseconds: positionMs);

  Map<String, Object?> toMap() => {'positionMs': positionMs, 'label': label, 'createdMs': createdMs};

  factory Bookmark.fromMap(Map<dynamic, dynamic> m) => Bookmark(
        positionMs: (m['positionMs'] as num?)?.toInt() ?? 0,
        label: (m['label'] as String?) ?? '',
        createdMs: (m['createdMs'] as num?)?.toInt() ?? 0,
      );
}

/// A named bucket of songs: a genre or a folder.
@immutable
class SongGroup {
  const SongGroup({required this.id, required this.name, required this.detail, required this.songs});
  final String id;
  final String name;

  /// Secondary line, e.g. the folder's path.
  final String detail;
  final List<Song> songs;
}

@immutable
class Album {
  const Album({
    required this.id,
    required this.title,
    required this.artist,
    required this.songs,
    this.year = 0,
  });

  final String id;
  final String title;
  final String artist;
  final List<Song> songs;
  final int year;

  Song get cover => songs.first;
  Duration get totalDuration =>
      songs.fold(Duration.zero, (sum, s) => sum + s.duration);
}

@immutable
class Artist {
  const Artist({required this.name, required this.songs, required this.albums});

  final String name;
  final List<Song> songs;
  final List<Album> albums;

  Song get cover => songs.first;
}

@immutable
class Playlist {
  const Playlist({
    required this.id,
    required this.name,
    required this.songIds,
    required this.createdMs,
  });

  final String id;
  final String name;
  final List<String> songIds;
  final int createdMs;

  Playlist copyWith({String? name, List<String>? songIds}) => Playlist(
        id: id,
        name: name ?? this.name,
        songIds: songIds ?? this.songIds,
        createdMs: createdMs,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'songIds': songIds,
        'createdMs': createdMs,
      };

  factory Playlist.fromMap(Map<dynamic, dynamic> m) => Playlist(
        id: m['id'] as String,
        name: m['name'] as String,
        songIds: List<String>.from(m['songIds'] as List? ?? const []),
        createdMs: (m['createdMs'] as num?)?.toInt() ?? 0,
      );
}

@immutable
class LyricLine {
  const LyricLine(this.time, this.text);
  final Duration time;
  final String text;
}

enum LyricsKind { synced, plain, instrumental }

@immutable
class Lyrics {
  const Lyrics({required this.kind, required this.lines, required this.source});

  final LyricsKind kind;

  /// For plain lyrics every line has [Duration.zero].
  final List<LyricLine> lines;

  /// `imported` or `lrclib`.
  final String source;

  bool get isSynced => kind == LyricsKind.synced;

  /// Index of the line being sung at [position], or -1 before the first line.
  int indexAt(Duration position) {
    if (!isSynced || lines.isEmpty) return -1;
    var lo = 0, hi = lines.length - 1, ans = -1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (lines[mid].time <= position) {
        ans = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return ans;
  }

  Map<String, Object?> toMap() => {
        'kind': kind.name,
        'source': source,
        'lines': [
          for (final l in lines) [l.time.inMilliseconds, l.text]
        ],
      };

  factory Lyrics.fromMap(Map<dynamic, dynamic> m) => Lyrics(
        kind: LyricsKind.values.firstWhere((k) => k.name == m['kind'],
            orElse: () => LyricsKind.plain),
        source: (m['source'] as String?) ?? 'imported',
        lines: [
          for (final l in (m['lines'] as List? ?? const []))
            LyricLine(Duration(milliseconds: (l[0] as num).toInt()), l[1] as String),
        ],
      );
}

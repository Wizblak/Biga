import 'package:biga/domain/models.dart';

Song song(String id, String title, {String artist = 'Artist', String album = 'Album', int track = 0, int added = 0, int ms = 180000, int year = 0}) =>
    Song(
      id: id,
      uri: 'content://media/external/audio/media/$id',
      title: title,
      artist: artist,
      album: album,
      albumId: album,
      durationMs: ms,
      dateAddedMs: added,
      trackNumber: track,
      year: year,
    );

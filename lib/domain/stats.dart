import '../data/collections.dart';
import 'library_index.dart';
import 'models.dart';

/// A ranked entry: something and how many plays it has.
class Ranked<T> {
  const Ranked(this.item, this.plays);
  final T item;
  final int plays;
}

/// Listening statistics computed from play counts. Durations are estimates
/// (plays x song length), since a play is counted when a song starts.
class ListeningStats {
  ListeningStats._({
    required this.totalPlays,
    required this.songsPlayed,
    required this.timeListened,
    required this.topSongs,
    required this.topArtists,
    required this.topAlbums,
    required this.topGenres,
    required this.libraryLength,
  });

  final int totalPlays;
  final int songsPlayed;
  final Duration timeListened;
  final List<Ranked<Song>> topSongs;
  final List<Ranked<String>> topArtists;
  final List<Ranked<Album>> topAlbums;
  final List<Ranked<String>> topGenres;
  final Duration libraryLength;

  factory ListeningStats.from(LibraryIndex index, Collections c, {int top = 10}) {
    var total = 0;
    var listened = Duration.zero;
    final songs = <Ranked<Song>>[];
    final artists = <String, int>{};
    final albums = <String, int>{};
    final genres = <String, int>{};
    for (final e in c.playCounts.entries) {
      final s = index.byId[e.key];
      if (s == null || e.value <= 0) continue;
      total += e.value;
      listened += s.duration * e.value;
      songs.add(Ranked(s, e.value));
      if (s.hasKnownArtist) artists[s.artist] = (artists[s.artist] ?? 0) + e.value;
      final ak = LibraryIndex.albumKeyOf(s);
      albums[ak] = (albums[ak] ?? 0) + e.value;
      if (s.genre.isNotEmpty) genres[s.genre] = (genres[s.genre] ?? 0) + e.value;
    }
    List<Ranked<T>> rank<T>(Iterable<Ranked<T>> items, int n) =>
        (items.toList()..sort((a, b) => b.plays.compareTo(a.plays))).take(n).toList();
    return ListeningStats._(
      totalPlays: total,
      songsPlayed: songs.length,
      timeListened: listened,
      topSongs: rank(songs, top),
      topArtists: rank([for (final e in artists.entries) Ranked(e.key, e.value)], 5),
      topAlbums: rank([
        for (final e in albums.entries)
          if (index.albumsById[e.key] != null) Ranked(index.albumsById[e.key]!, e.value),
      ], 5),
      topGenres: rank([for (final e in genres.entries) Ranked(e.key, e.value)], 5),
      libraryLength: index.songs.fold(Duration.zero, (d, s) => d + s.duration),
    );
  }
}

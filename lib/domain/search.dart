import 'library_index.dart';
import 'models.dart';

class SearchResults {
  const SearchResults(this.songs, this.albums, this.artists);
  final List<Song> songs;
  final List<Album> albums;
  final List<Artist> artists;

  bool get isEmpty => songs.isEmpty && albums.isEmpty && artists.isEmpty;
  static const empty = SearchResults([], [], []);
}

String normalize(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r"[^\p{L}\p{N}\s]", unicode: true), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Scores: prefix match beats word-prefix match beats substring match.
int _score(String haystack, String needle) {
  final h = normalize(haystack);
  if (h.startsWith(needle)) return 3;
  if (h.contains(' $needle')) return 2;
  if (h.contains(needle)) return 1;
  return 0;
}

SearchResults search(LibraryIndex index, String query, {int limit = 50}) {
  final q = normalize(query);
  if (q.isEmpty) return SearchResults.empty;

  List<T> rank<T>(Iterable<T> items, String Function(T) key) {
    final scored = <(int, T)>[];
    for (final it in items) {
      final s = _score(key(it), q);
      if (s > 0) scored.add((s, it));
    }
    scored.sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final e in scored.take(limit)) e.$2];
  }

  return SearchResults(
    rank(index.songs, (s) => '${s.title} ${s.artist} ${s.album} ${s.genre}'),
    rank(index.albums, (a) => '${a.title} ${a.artist}'),
    rank(index.artists, (a) => a.name),
  );
}

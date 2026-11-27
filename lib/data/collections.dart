import 'package:flutter/foundation.dart';

import '../domain/models.dart';
import 'storage.dart';

/// Favorites, playlists and listening stats. Immutable; notifiers swap it.
@immutable
class Collections {
  const Collections({
    this.favorites = const [],
    this.playlists = const [],
    this.playCounts = const {},
    this.lastPlayed = const {},
    this.bookmarks = const {},
  });

  /// Song ids, most recently favorited first.
  final List<String> favorites;
  final List<Playlist> playlists;
  final Map<String, int> playCounts;

  /// Song id -> epoch ms.
  final Map<String, int> lastPlayed;

  /// Song id -> bookmarks, sorted by position.
  final Map<String, List<Bookmark>> bookmarks;

  List<Bookmark> bookmarksFor(String id) => bookmarks[id] ?? const [];

  Collections addBookmark(String id, Bookmark b) {
    final list = [...bookmarksFor(id), b]..sort((x, y) => x.positionMs.compareTo(y.positionMs));
    return copyWith(bookmarks: {...bookmarks, id: list});
  }

  Collections removeBookmark(String id, int createdMs) {
    final list = [for (final b in bookmarksFor(id)) if (b.createdMs != createdMs) b];
    final next = {...bookmarks};
    if (list.isEmpty) {
      next.remove(id);
    } else {
      next[id] = list;
    }
    return copyWith(bookmarks: next);
  }

  bool isFavorite(String id) => favorites.contains(id);

  List<String> recentlyPlayedIds({int limit = 20}) {
    final e = lastPlayed.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return [for (final x in e.take(limit)) x.key];
  }

  List<String> mostPlayedIds({int limit = 20, int minPlays = 2}) {
    final e = playCounts.entries.where((x) => x.value >= minPlays).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [for (final x in e.take(limit)) x.key];
  }

  Collections copyWith({
    List<String>? favorites,
    List<Playlist>? playlists,
    Map<String, int>? playCounts,
    Map<String, int>? lastPlayed,
    Map<String, List<Bookmark>>? bookmarks,
  }) =>
      Collections(
        favorites: favorites ?? this.favorites,
        playlists: playlists ?? this.playlists,
        playCounts: playCounts ?? this.playCounts,
        lastPlayed: lastPlayed ?? this.lastPlayed,
        bookmarks: bookmarks ?? this.bookmarks,
      );

  Collections toggleFavorite(String id) => copyWith(
        favorites: isFavorite(id) ? [for (final f in favorites) if (f != id) f] : [id, ...favorites],
      );

  Collections recordPlay(String id, int nowMs) => copyWith(
        playCounts: {...playCounts, id: (playCounts[id] ?? 0) + 1},
        lastPlayed: {...lastPlayed, id: nowMs},
      );

  Collections upsertPlaylist(Playlist p) {
    final exists = playlists.any((x) => x.id == p.id);
    return copyWith(
      playlists: exists ? [for (final x in playlists) x.id == p.id ? p : x] : [...playlists, p],
    );
  }

  Collections deletePlaylist(String id) =>
      copyWith(playlists: [for (final p in playlists) if (p.id != id) p]);

  Collections addToPlaylist(String playlistId, List<String> songIds) {
    final p = playlists.firstWhere((x) => x.id == playlistId);
    final merged = [...p.songIds, ...songIds.where((id) => !p.songIds.contains(id))];
    return upsertPlaylist(p.copyWith(songIds: merged));
  }

  /// Drops references to songs that no longer exist.
  Collections pruneTo(Set<String> known) => copyWith(
        favorites: [for (final f in favorites) if (known.contains(f)) f],
        playlists: [
          for (final p in playlists)
            p.copyWith(songIds: [for (final s in p.songIds) if (known.contains(s)) s])
        ],
        bookmarks: {
          for (final e in bookmarks.entries)
            if (known.contains(e.key)) e.key: e.value
        },
      );

  Map<String, Object?> toMap() => {
        'favorites': favorites,
        'playlists': [for (final p in playlists) p.toMap()],
        'playCounts': playCounts,
        'lastPlayed': lastPlayed,
        'bookmarks': {
          for (final e in bookmarks.entries) e.key: [for (final b in e.value) b.toMap()]
        },
      };

  factory Collections.fromMap(Map<dynamic, dynamic> m) => Collections(
        favorites: List<String>.from(m['favorites'] as List? ?? const []),
        playlists: [for (final p in (m['playlists'] as List? ?? const [])) Playlist.fromMap(p as Map)],
        playCounts: {
          for (final e in ((m['playCounts'] as Map?) ?? const {}).entries)
            '${e.key}': (e.value as num).toInt()
        },
        lastPlayed: {
          for (final e in ((m['lastPlayed'] as Map?) ?? const {}).entries)
            '${e.key}': (e.value as num).toInt()
        },
        bookmarks: {
          for (final e in ((m['bookmarks'] as Map?) ?? const {}).entries)
            if (e.value is List) '${e.key}': [for (final b in e.value as List) if (b is Map) Bookmark.fromMap(b)]
        },
      );

  static Collections load() {
    final raw = Boxes.get(Boxes.collections).get('collections');
    return raw is Map ? Collections.fromMap(raw) : const Collections();
  }

  Future<void> save() => Boxes.get(Boxes.collections).put('collections', toMap());
}

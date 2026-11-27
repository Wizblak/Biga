import 'models.dart';

enum SongSort { title, artist, album, recentlyAdded, duration }

/// Immutable, pre-grouped view of the library. Built once per scan so screens
/// with 10,000+ songs never regroup on every frame.
class LibraryIndex {
  LibraryIndex(List<Song> songs)
      : songs = List.unmodifiable(songs),
        byId = {for (final s in songs) s.id: s} {
    final albumMap = <String, List<Song>>{};
    for (final s in songs) {
      albumMap.putIfAbsent(_albumKey(s), () => []).add(s);
    }
    final albumList = <Album>[];
    albumMap.forEach((key, list) {
      list.sort((a, b) {
        final t = a.trackNumber.compareTo(b.trackNumber);
        return t != 0 ? t : _cmp(a.title, b.title);
      });
      final artists = list.map((s) => s.artist).toSet();
      albumList.add(Album(
        id: key,
        title: list.first.album,
        artist: artists.length == 1 ? artists.first : 'Various artists',
        songs: List.unmodifiable(list),
        year: list.map((s) => s.year).fold(0, (a, b) => a > b ? a : b),
      ));
    });
    albumList.sort((a, b) => _cmp(a.title, b.title));
    albums = List.unmodifiable(albumList);
    albumsById = {for (final a in albums) a.id: a};

    final artistMap = <String, List<Song>>{};
    for (final s in songs) {
      artistMap.putIfAbsent(s.artist, () => []).add(s);
    }
    final artistList = <Artist>[];
    artistMap.forEach((name, list) {
      list.sort((a, b) => _cmp(a.title, b.title));
      final ids = list.map(_albumKey).toSet();
      artistList.add(Artist(
        name: name,
        songs: List.unmodifiable(list),
        albums: [for (final id in ids) albumsById[id]!],
      ));
    });
    artistList.sort((a, b) {
      // Unknown artist always last.
      if (a.name == Song.unknownArtist) return 1;
      if (b.name == Song.unknownArtist) return -1;
      return _cmp(a.name, b.name);
    });
    artists = List.unmodifiable(artistList);
    artistsByName = {for (final a in artists) a.name: a};

    genres = _group(songs, (s) => s.genre.isEmpty ? unknownGenre : s.genre, (k) => k, (k) => '', unknownGenre);
    folders = _group(songs, folderOf, folderName, folderDetail, '');
    groupsById = {
      for (final g in genres) 'genre:${g.id}': g,
      for (final f in folders) 'folder:${f.id}': f,
    };
  }

  static const unknownGenre = 'Unknown genre';
  static const importedFolder = 'Added to Biga';

  /// Folder of a song: its directory, or a shared bucket for imported files.
  static String folderOf(Song s) {
    if (s.source == SongSource.imported) return importedFolder;
    final p = s.path;
    if (p == null || p.isEmpty) return 'Unknown folder';
    final slash = p.lastIndexOf('/');
    return slash <= 0 ? '/' : p.substring(0, slash);
  }

  static String folderName(String dir) {
    final slash = dir.lastIndexOf('/');
    final name = slash < 0 ? dir : dir.substring(slash + 1);
    return name.isEmpty ? dir : name;
  }

  /// `/storage/emulated/0/Music/Afro` -> `Music/Afro`, for the second line.
  static String folderDetail(String dir) =>
      dir.replaceFirst(RegExp(r'^/storage/emulated/\d+/?'), '').replaceFirst(RegExp(r'^/storage/[^/]+/?'), 'SD card/');

  static List<SongGroup> _group(
    List<Song> songs,
    String Function(Song) keyOf,
    String Function(String) nameOf,
    String Function(String) detailOf,
    String last,
  ) {
    final map = <String, List<Song>>{};
    for (final s in songs) {
      map.putIfAbsent(keyOf(s), () => []).add(s);
    }
    final out = [
      for (final e in map.entries)
        SongGroup(
          id: e.key,
          name: nameOf(e.key),
          detail: detailOf(e.key),
          songs: List.unmodifiable(e.value..sort((a, b) => _cmp(a.title, b.title))),
        )
    ];
    out.sort((a, b) {
      if (a.id == last) return 1;
      if (b.id == last) return -1;
      final c = _cmp(a.name, b.name);
      return c != 0 ? c : _cmp(a.detail, b.detail);
    });
    return List.unmodifiable(out);
  }

  final List<Song> songs;
  final Map<String, Song> byId;
  late final List<Album> albums;
  late final Map<String, Album> albumsById;
  late final List<Artist> artists;
  late final Map<String, Artist> artistsByName;
  late final List<SongGroup> genres;
  late final List<SongGroup> folders;

  /// `genre:<name>` or `folder:<path>` -> group.
  late final Map<String, SongGroup> groupsById;

  bool get isEmpty => songs.isEmpty;

  static String albumKeyOf(Song s) => _albumKey(s);

  static String _albumKey(Song s) =>
      s.albumId.isNotEmpty ? 'a:${s.albumId}' : 'n:${s.album.toLowerCase()}';

  List<Song> resolve(Iterable<String> ids) =>
      [for (final id in ids) if (byId[id] != null) byId[id]!];

  List<Song> sorted(SongSort sort) {
    final list = [...songs];
    switch (sort) {
      case SongSort.title:
        list.sort((a, b) => _cmp(a.title, b.title));
      case SongSort.artist:
        list.sort((a, b) {
          final c = _cmp(a.artist, b.artist);
          return c != 0 ? c : _cmp(a.title, b.title);
        });
      case SongSort.album:
        list.sort((a, b) {
          final c = _cmp(a.album, b.album);
          return c != 0 ? c : a.trackNumber.compareTo(b.trackNumber);
        });
      case SongSort.recentlyAdded:
        list.sort((a, b) => b.dateAddedMs.compareTo(a.dateAddedMs));
      case SongSort.duration:
        list.sort((a, b) => b.durationMs.compareTo(a.durationMs));
    }
    return list;
  }

  static int _cmp(String a, String b) => a.toLowerCase().compareTo(b.toLowerCase());
}

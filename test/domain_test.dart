import 'package:biga/domain/library_index.dart';
import 'package:biga/domain/lrc.dart';
import 'package:biga/domain/models.dart';
import 'package:biga/domain/search.dart';
import 'package:biga/domain/stats.dart';
import 'package:biga/data/collections.dart';
import 'package:biga/domain/title_cleaner.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  group('parseLrc', () {
    test('reads timed lines, fractions and offset', () {
      final l = parseLrc('[ar:Someone]\n[offset:500]\n[00:01.50]One\n[00:03.250]Two\n[01:00]Three')!;
      expect(l.kind, LyricsKind.synced);
      expect(l.lines.map((x) => x.text), ['One', 'Two', 'Three']);
      expect(l.lines[0].time, const Duration(milliseconds: 1000));
      expect(l.lines[1].time, const Duration(milliseconds: 2750));
      expect(l.lines[2].time, const Duration(milliseconds: 59500));
    });

    test('expands lines with several tags and sorts them', () {
      final l = parseLrc('[00:10.00][00:02.00]Chorus\n[00:05.00]Verse')!;
      expect(l.lines.map((x) => x.text), ['Chorus', 'Verse', 'Chorus']);
    });

    test('returns null without timed lines', () {
      expect(parseLrc('just words\nno tags'), isNull);
    });
  });

  test('Lyrics.indexAt finds the active line', () {
    final l = parseLrc('[00:01.00]a\n[00:05.00]b\n[00:09.00]c')!;
    expect(l.indexAt(Duration.zero), -1);
    expect(l.indexAt(const Duration(seconds: 1)), 0);
    expect(l.indexAt(const Duration(seconds: 7)), 1);
    expect(l.indexAt(const Duration(minutes: 5)), 2);
  });

  group('cleanTitle', () {
    test('strips noise and underscores', () {
      expect(cleanTitle('Paradise_(Official_Video).mp3').title, 'Paradise');
      expect(cleanTitle('Yellow [Lyrics]').title, 'Yellow');
      expect(cleanTitle('Fix You Official Audio').title, 'Fix You');
    });

    test('splits Artist - Title only when the artist tag is missing', () {
      final c = cleanTitle('Coldplay_-_Paradise__Official_Video_', hasArtistTag: false);
      expect(c.title, 'Paradise');
      expect(c.artist, 'Coldplay');
      expect(cleanTitle('Coldplay - Paradise').artist, isNull);
    });

    test('restores apostrophes', () {
      expect(cleanTitle('Can_t_Stop').title, "Can't Stop");
      expect(cleanTitle('It_s_Time').title, "It's Time");
    });

    test('isUnknownTag', () {
      expect(isUnknownTag('<unknown>'), isTrue);
      expect(isUnknownTag(null), isTrue);
      expect(isUnknownTag('Adele'), isFalse);
    });
  });

  group('LibraryIndex', () {
    final songs = [
      song('1', 'B side', artist: 'Zed', album: 'Night', track: 2, added: 30),
      song('2', 'A side', artist: 'Zed', album: 'Night', track: 1, added: 10),
      song('3', 'Solo', artist: Song.unknownArtist, album: 'Loose', added: 20),
      song('4', 'Collab', artist: 'Amy', album: 'Night', track: 3, added: 40),
    ];
    final index = LibraryIndex(songs);

    test('groups albums in track order and marks mixed artists', () {
      final night = index.albums.firstWhere((a) => a.title == 'Night');
      expect(night.songs.map((s) => s.id), ['2', '1', '4']);
      expect(night.artist, 'Various artists');
    });

    test('keeps the unknown artist last', () {
      expect(index.artists.map((a) => a.name), ['Amy', 'Zed', Song.unknownArtist]);
    });

    test('sorts and resolves', () {
      expect(index.sorted(SongSort.title).first.title, 'A side');
      expect(index.sorted(SongSort.recentlyAdded).first.id, '4');
      expect(index.resolve(['4', 'missing', '1']).map((s) => s.id), ['4', '1']);
    });

    test('handles 10,000 songs quickly', () {
      final big = [for (var i = 0; i < 10000; i++) song('$i', 'Song $i', artist: 'Artist ${i % 300}', album: 'Album ${i % 800}')];
      final sw = Stopwatch()..start();
      final idx = LibraryIndex(big);
      final r = search(idx, 'song 99');
      sw.stop();
      expect(idx.albums.length, 800);
      expect(r.songs, isNotEmpty);
      expect(sw.elapsedMilliseconds, lessThan(2000));
    });
  });

  group('search', () {
    final index = LibraryIndex([
      song('1', 'Paradise', artist: 'Coldplay'),
      song('2', 'Lost in Paradise', artist: 'Other'),
      song('3', "Don't Stop", artist: 'Fleetwood Mac'),
    ]);

    test('ranks prefix matches first', () {
      expect(search(index, 'para').songs.map((s) => s.id), ['1', '2']);
    });

    test('ignores case and punctuation', () {
      expect(search(index, 'DONT').songs, isEmpty); // apostrophe becomes a space
      expect(search(index, 'don t').songs.single.id, '3');
      expect(search(index, 'fleetwood').artists.single.name, 'Fleetwood Mac');
    });

    test('empty query returns nothing', () {
      expect(search(index, '  ').isEmpty, isTrue);
    });
  });

  group('genres and folders', () {
    Song at(String id, String path, {String genre = ''}) => Song(
          id: id,
          uri: 'content://x/$id',
          title: 'T$id',
          artist: 'A',
          album: 'B',
          albumId: 'B',
          durationMs: 1000,
          dateAddedMs: 0,
          path: path,
          genre: genre,
        );
    final index = LibraryIndex([
      at('1', '/storage/emulated/0/Music/Afro/a.mp3', genre: 'Afrobeats'),
      at('2', '/storage/emulated/0/Music/Afro/b.mp3', genre: 'Afrobeats'),
      at('3', '/storage/emulated/0/Download/c.mp3'),
      at('4', '/storage/1A2B-3C4D/Jazz/d.flac', genre: 'Jazz'),
    ]);

    test('groups by genre with unknown last', () {
      expect(index.genres.map((g) => g.name), ['Afrobeats', 'Jazz', LibraryIndex.unknownGenre]);
      expect(index.genres.first.songs.length, 2);
    });

    test('groups by folder with readable paths', () {
      final afro = index.folders.firstWhere((f) => f.name == 'Afro');
      expect(afro.detail, 'Music/Afro');
      expect(afro.songs.length, 2);
      expect(index.folders.firstWhere((f) => f.name == 'Jazz').detail, 'SD card/Jazz');
      expect(index.groupsById.containsKey('genre:Jazz'), isTrue);
    });

    test('search matches genre', () {
      expect(search(index, 'afrobeats').songs.length, 2);
    });
  });

  test('cleanGenre maps ID3 numbers and drops junk', () {
    expect(cleanGenre('(17)'), 'Rock');
    expect(cleanGenre('13'), 'Pop');
    expect(cleanGenre('(13)Synth Pop'), 'Synth Pop');
    expect(cleanGenre('Afrobeats; Pop'), 'Afrobeats');
    expect(cleanGenre('<unknown>'), '');
    expect(cleanGenre(null), '');
  });

  test('ListeningStats ranks songs, artists and genres', () {
    final index = LibraryIndex([
      song('1', 'One', artist: 'Ayra', ms: 60000),
      song('2', 'Two', artist: 'Ayra', ms: 60000),
      song('3', 'Three', artist: 'Tems', ms: 120000),
    ]);
    const c = Collections(playCounts: {'1': 3, '2': 1, '3': 5, 'gone': 9});
    final s = ListeningStats.from(index, c);
    expect(s.totalPlays, 9);
    expect(s.songsPlayed, 3);
    expect(s.timeListened, const Duration(minutes: 14));
    expect(s.topSongs.first.item.id, '3');
    expect(s.topArtists.map((r) => r.item), ['Tems', 'Ayra']);
    expect(s.topArtists.last.plays, 4);
  });
}

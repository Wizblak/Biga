// Boots the real Biga app in widget tests with sample data, no device needed.
import 'dart:io';

import 'package:biga/app.dart';
import 'package:biga/audio/biga_audio_handler.dart';
import 'package:biga/data/artwork.dart';
import 'package:biga/data/settings.dart';
import 'package:biga/data/storage.dart';
import 'package:biga/domain/models.dart';
import 'package:biga/state/providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

/// Covers for screenshots; widget tests use the built-in placeholder art.
final coverDir = Platform.environment['BIGA_COVERS'];

const sampleAlbums = [
  ('Golden Hour Letters', 'Ama Serwaa', 0),
  ('Lagoon Lights', 'Kofi & The Tide', 1),
  ('Night Bus Home', 'Nia Okafor', 2),
  ('Green Season', 'Tunde Ade', 3),
  ('Velvet Static', 'Luna Mares', 4),
  ('Sunday Kitchen', 'Ama Serwaa', 5),
  ('Blue Cassette', 'The Quiet Hours', 6),
  // Deliberately long, to prove long names never overflow.
  (
    'An Extremely Long Album Title That Keeps Going (Deluxe Anniversary Edition)',
    'The Very Long Named Orchestra and Friends Featuring Everybody',
    7,
  ),
];

const _titles = [
  'Slow Morning',
  'Paper Planes Over Accra',
  'Hold the Light',
  'Waves Remember',
  'Late Train',
  'Sweet Like Mango',
  'Coastline',
  'All the Stars Tonight',
  'Mother Tongue',
  'Small Victories',
  'City in the Rain',
  'Halfway Home',
  'Dance It Off',
  'Lanterns',
  'Second Wind',
  'A Song With A Ridiculously Long Title That Would Never Fit On Any Phone Screen (Extended Remix)',
  'Blue Hour',
  'Palm Wine',
  'Run With Me',
  'Quiet Fire',
  'Harbour',
  'Sundown Radio',
  'Gold Dust',
  'Echoes',
];

const _genres = [
  'Afrobeats',
  'Highlife',
  'R&B',
  'Afro-soul',
  'Indie Pop',
  'Afrobeats',
  'Jazz',
  'Progressive Psychedelic Afro-Jazz Fusion',
];

List<Song> sampleSongs() => [
  for (var i = 0; i < _titles.length; i++)
    Song(
      id: 'ms:${i + 1}',
      uri: 'content://media/external/audio/media/${i + 1}',
      title: _titles[i],
      artist: sampleAlbums[i % sampleAlbums.length].$2,
      album: sampleAlbums[i % sampleAlbums.length].$1,
      albumId: '${sampleAlbums[i % sampleAlbums.length].$3 + 100}',
      durationMs: i == 15 ? 3 * 3600 * 1000 : 150000 + (i * 17311) % 120000,
      dateAddedMs: 1764000000000 - i * 86400000,
      trackNumber: i ~/ sampleAlbums.length + 1,
      year: 2024 + i % 3,
      path: '/storage/emulated/0/Music/${sampleAlbums[i % sampleAlbums.length].$1}/${_titles[i]}.mp3',
      mimeType: 'audio/mpeg',
      genre: _genres[i % _genres.length],
    ),
];

Future<void> loadAppFonts() async {
  final manrope = FontLoader('Manrope')..addFont(rootBundle.load('assets/fonts/Manrope.ttf'));
  await manrope.load();
  final iconFile = File('/opt/fl/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (iconFile.existsSync()) {
    final icons = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(iconFile.readAsBytesSync())));
    await icons.load();
  }
  // The player uses the phone's Roboto; load it so text measures like on a device.
  final roboto = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium']) {
    final f = File('/opt/fl/flutter/bin/cache/artifacts/material_fonts/Roboto-$w.ttf');
    if (f.existsSync()) roboto.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  }
  await roboto.load();
}

void mockPlatformChannels() {
  final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  m.setMockMethodCallHandler(const MethodChannel('app.biga/media'), (call) async {
    switch (call.method) {
      case 'artwork':
        final dir = coverDir;
        if (dir == null) return null;
        final uri = (call.arguments as Map)['uri'] as String;
        final id = int.parse(uri.split('/').last);
        return File('$dir/c${sampleAlbums[(id - 1) % sampleAlbums.length].$3}.jpg').readAsBytesSync();
      case 'sdkInt':
        return 34;
      case 'querySongs':
        return <Object?>[];
    }
    return null;
  });
  for (final name in [
    'com.ryanheise.just_audio.methods',
    'com.ryanheise.audio_session',
    'com.ryanheise.android_audio_manager',
    'com.ryanheise.av_audio_session',
    'flutter.baseflow.com/permissions/methods',
    'io.material.plugins/dynamic_color',
  ]) {
    m.setMockMethodCallHandler(MethodChannel(name), (call) async => null);
  }
}

/// Opens Hive in a temp folder and fills it with a sample library.
Future<List<Song>> seedStorage({bool empty = false}) async {
  final dir = Directory.systemTemp.createTempSync('biga_test');
  Hive.init(dir.path);
  for (final b in Boxes.all) {
    await Hive.openBox<dynamic>(b);
  }
  final songs = empty ? <Song>[] : sampleSongs();
  await Boxes.get(Boxes.library).put('songs', [for (final s in songs) s.toMap()]);
  await Boxes.get(Boxes.collections).put('collections', {
    'favorites': ['ms:2', 'ms:6', 'ms:9', 'ms:16', 'ms:18'],
    'playlists': [
      {
        'id': 'pl_1',
        'name': 'Sunday Drive',
        'songIds': ['ms:1', 'ms:7', 'ms:12', 'ms:20'],
        'createdMs': 1,
      },
      {
        'id': 'pl_2',
        'name': 'A Playlist Name That Is Much Too Long For Any Normal Screen',
        'songIds': ['ms:16', 'ms:11'],
        'createdMs': 2,
      },
    ],
    'playCounts': {'ms:2': 14, 'ms:6': 11, 'ms:9': 9, 'ms:16': 7, 'ms:3': 5, 'ms:12': 4, 'ms:18': 3, 'ms:5': 2},
    'lastPlayed': {'ms:2': 9, 'ms:9': 8, 'ms:16': 7, 'ms:6': 6, 'ms:3': 5, 'ms:12': 4},
    'bookmarks': {
      'ms:16': [
        {'positionMs': 600000, 'label': 'Chapter two, where the story finally gets going properly', 'createdMs': 1},
        {'positionMs': 3600000, 'label': 'Interview', 'createdMs': 2},
      ],
    },
  });
  await Boxes.get(Boxes.lyrics).put('ms:16', {
    'kind': 'synced',
    'source': 'imported',
    'lines': [
      for (final (i, l) in [
        'Folded the morning into paper wings',
        'Sent them flying over Accra, past every rooftop and every street that ever knew my name',
        'Hold on, the city knows your name',
        'Paper planes, paper planes',
      ].indexed)
        [i * 4000, l],
    ],
  });
  return songs;
}

class BootedApp {
  BootedApp(this.container, this.handler);
  final ProviderContainer container;
  final BigaAudioHandler handler;
}

/// Pumps the whole app. [playingIndex] loads that song so the mini player shows.
Future<BootedApp> bootApp(
  WidgetTester tester, {
  required List<Song> songs,
  Size size = const Size(411, 891),
  double textScale = 1.0,
  AppearanceMode mode = AppearanceMode.dark,
  TextSize textSize = TextSize.standard,
  int? playingIndex = 15,
}) async {
  tester.view.devicePixelRatio = 2.625;
  tester.view.physicalSize = size * 2.625;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  await tester.runAsync(
    () =>
        Boxes.get(Boxes.settings)
            .put('settings', const Settings().copyWith(appearance: mode, textSize: textSize).toMap()),
  );
  final artwork = ArtworkService();
  final handler = BigaAudioHandler(artwork: artwork);
  final container = ProviderContainer(
    overrides: [audioHandlerProvider.overrideWithValue(handler), artworkServiceProvider.overrideWithValue(artwork)],
  );
  if (playingIndex != null && songs.isNotEmpty) {
    handler.songs.add(songs);
    handler.currentIndex.add(playingIndex);
  }
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const BigaApp()));
  await settle(tester);
  return BootedApp(container, handler);
}

/// Lets real async work (images, storage) finish between frames.
Future<void> settle(WidgetTester tester, {int rounds = 4}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 300));
  }
}

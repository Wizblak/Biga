// Renders preview screenshots of the real app with sample data.
// Run: flutter test test_screens --update-goldens
import 'dart:io';

import 'package:biga/app.dart';
import 'package:biga/audio/biga_audio_handler.dart';
import 'package:biga/data/artwork.dart';
import 'package:biga/data/settings.dart';
import 'package:biga/data/storage.dart';
import 'package:biga/domain/models.dart';
import 'package:biga/state/providers.dart';
import 'package:biga/ui/routes.dart';
import 'package:biga/ui/shell.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';

final coverDir = Platform.environment['BIGA_COVERS']!;

const _albums = [
  ('Golden Hour Letters', 'Ama Serwaa', 0),
  ('Lagoon Lights', 'Kofi & The Tide', 1),
  ('Night Bus Home', 'Nia Okafor', 2),
  ('Green Season', 'Tunde Ade', 3),
  ('Velvet Static', 'Luna Mares', 4),
  ('Sunday Kitchen', 'Ama Serwaa', 5),
  ('Blue Cassette', 'The Quiet Hours', 6),
  ('Ember Avenue', 'Nia Okafor', 7),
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
  'Afterglow',
  'Blue Hour',
  'Palm Wine',
  'Run With Me',
  'Quiet Fire',
  'Harbour',
  'Sundown Radio',
  'Gold Dust',
  'Echoes',
];

const _genres = ['Afrobeats', 'Highlife', 'R&B', 'Afro-soul', 'Indie Pop', 'Afrobeats', 'Jazz', 'R&B'];

List<Song> sampleSongs() {
  final out = <Song>[];
  for (var i = 0; i < _titles.length; i++) {
    final a = _albums[i % _albums.length];
    out.add(
      Song(
        id: 'ms:${i + 1}',
        uri: 'content://media/external/audio/media/${i + 1}',
        title: _titles[i],
        artist: a.$2,
        album: a.$1,
        albumId: '${a.$3 + 100}',
        durationMs: 150000 + (i * 17311) % 120000,
        dateAddedMs: 1764000000000 - i * 86400000,
        trackNumber: i ~/ _albums.length + 1,
        year: 2024 + i % 3,
        path: '/storage/emulated/0/Music/${a.$1}/${_titles[i]}.mp3',
        mimeType: 'audio/mpeg',
        genre: _genres[i % _genres.length],
      ),
    );
  }
  return out;
}

Future<void> loadFonts() async {
  final manrope = FontLoader('Manrope')..addFont(rootBundle.load('assets/fonts/Manrope.ttf'));
  await manrope.load();
  final iconFile = File('/opt/fl/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  final icons = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(iconFile.readAsBytesSync())));
  await icons.load();
  // The player uses the phone's Roboto; load it so text measures like on a device.
  final roboto = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium']) {
    final f = File('/opt/fl/flutter/bin/cache/artifacts/material_fonts/Roboto-$w.ttf');
    if (f.existsSync()) roboto.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  }
  await roboto.load();
}

void mockChannels() {
  final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  m.setMockMethodCallHandler(const MethodChannel('app.biga/media'), (call) async {
    switch (call.method) {
      case 'artwork':
        final uri = (call.arguments as Map)['uri'] as String;
        final id = int.parse(uri.split('/').last);
        final cover = (id - 1) % _albums.length;
        return File('$coverDir/c${_albums[cover].$3}.jpg').readAsBytesSync();
      case 'sdkInt':
        return 34;
      case 'querySongs':
        return [];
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

Future<void> settle(WidgetTester tester, {int rounds = 6}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  late List<Song> songs;
  late BigaAudioHandler handler;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    mockChannels();
    await loadFonts();
    final dir = Directory.systemTemp.createTempSync('biga_shots');
    Hive.init(dir.path);
    for (final b in Boxes.all) {
      await Hive.openBox<dynamic>(b);
    }
    songs = sampleSongs();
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
          'name': 'Late Night Study',
          'songIds': ['ms:4', 'ms:11', 'ms:17'],
          'createdMs': 2,
        },
      ],
      'playCounts': {'ms:2': 14, 'ms:6': 11, 'ms:9': 9, 'ms:16': 7, 'ms:3': 5, 'ms:12': 4, 'ms:18': 3, 'ms:5': 2},
      'lastPlayed': {'ms:2': 9, 'ms:9': 8, 'ms:16': 7, 'ms:6': 6, 'ms:3': 5, 'ms:12': 4},
    });
    await Boxes.get(Boxes.lyrics).put('ms:2', {
      'kind': 'synced',
      'source': 'imported',
      'lines': [
        for (final (i, l) in [
          'Folded the morning into paper wings',
          'Sent them flying over Accra',
          'Every rooftop singing back to me',
          'Hold on, the city knows your name',
          'Hold on, the light is on its way',
          'Paper planes, paper planes',
          'Carry me home before the rain',
        ].indexed)
          [i * 4000, l],
      ],
    });
  });

  Future<ProviderContainer> boot(WidgetTester tester, {AppearanceMode mode = AppearanceMode.dark}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    await tester.runAsync(
      () => Boxes.get(Boxes.settings).put('settings', const Settings().copyWith(appearance: mode).toMap()),
    );
    final artwork = ArtworkService();
    handler = BigaAudioHandler(artwork: artwork);
    final container = ProviderContainer(
      overrides: [audioHandlerProvider.overrideWithValue(handler), artworkServiceProvider.overrideWithValue(artwork)],
    );
    // Pretend a song is loaded so the mini player shows.
    handler.songs.add(songs.sublist(0, 12));
    handler.currentIndex.add(1);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const BigaApp()));
    await settle(tester);
    return container;
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await settle(tester, rounds: 4);
    await expectLater(find.byType(BigaApp), matchesGoldenFile('shots/$name.png'));
  }

  BuildContext shellContext(WidgetTester tester) => shellNavigatorKey.currentContext!;

  testWidgets('screens', (tester) async {
    final c = await boot(tester);
    await shot(tester, '01-home');

    for (final (i, name) in [(1, '02-songs'), (2, '03-albums'), (3, '04-artists'), (4, '05-playlists')]) {
      c.read(tabIndexProvider.notifier).set(i);
      await settle(tester);
      await shot(tester, name);
    }
    c.read(tabIndexProvider.notifier).set(0);
    await settle(tester);

    openNowPlaying(shellContext(tester));
    await settle(tester, rounds: 8);
    await shot(tester, '06-now-playing');

    await tester.tap(find.text('Lyrics').last);
    await settle(tester, rounds: 8);
    await shot(tester, '07-lyrics');
    await tester.tap(find.text('Lyrics').last);
    await settle(tester);
    Navigator.of(shellContext(tester), rootNavigator: true).pop();
    await settle(tester);

    openStats(shellContext(tester));
    await settle(tester);
    await shot(tester, '08-your-listening');
    Navigator.of(shellContext(tester)).pop();
    await settle(tester);

    openSettings(shellContext(tester));
    await settle(tester);
    await shot(tester, '09-settings');
  });

  testWidgets('light mode', (tester) async {
    final c = await boot(tester, mode: AppearanceMode.light);
    await settle(tester);
    await shot(tester, '10-home-light');
    openNowPlaying(shellContext(tester));
    await settle(tester, rounds: 8);
    await shot(tester, '11-now-playing-light');
    c.read(tabIndexProvider.notifier).set(0);
  });
}

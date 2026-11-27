// Layout checks: every screen and sheet at several screen sizes, in portrait
// and landscape, with text from 100% to 200%. Any overflow, clipping error or
// layout exception fails the test, with the screen and size in the message.
import 'package:biga/data/settings.dart';
import 'package:biga/domain/models.dart';
import 'package:biga/state/providers.dart';
import 'package:biga/ui/routes.dart';
import 'package:biga/ui/screens/now_playing.dart';
import 'package:biga/ui/screens/bookmarks_sheet.dart';
import 'package:biga/ui/screens/equalizer_sheet.dart';
import 'package:biga/ui/screens/group_list_page.dart';
import 'package:biga/ui/screens/playback_sheet.dart';
import 'package:biga/ui/screens/queue_sheet.dart';
import 'package:biga/ui/screens/sleep_timer_sheet.dart';
import 'package:biga/ui/screens/song_details_sheet.dart';
import 'package:biga/ui/sheets.dart';
import 'package:biga/ui/shell.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app_harness.dart';

const sizes = <String, Size>{
  'small phone 320x568': Size(320, 568),
  'phone 360x640': Size(360, 640),
  'large phone 430x932': Size(430, 932),
  'phone landscape 780x360': Size(780, 360),
  'tablet 800x1280': Size(800, 1280),
  'tablet landscape 1280x800': Size(1280, 800),
};

const textScales = [1.0, 1.3, 2.0];

void main() {
  late List<Song> songs;

  setUpAll(() async {
    mockPlatformChannels();
    await loadAppFonts();
    songs = await seedStorage();
  });

  for (final e in sizes.entries) {
    for (final scale in textScales) {
      testWidgets('every screen fits: ${e.key}, text ${(scale * 100).round()}%', (tester) async {
        final problems = await walkAllScreens(tester, songs, e.value, scale);
        expect(problems, isEmpty, reason: problems.join('\n'));
      });
    }
  }

  testWidgets('light mode and large in-app text on a small phone', (tester) async {
    final problems = await walkAllScreens(
      tester,
      songs,
      const Size(320, 568),
      1.3,
      mode: AppearanceMode.light,
      textSize: TextSize.large,
    );
    expect(problems, isEmpty, reason: problems.join('\n'));
  });

  testWidgets('the player fits a 360x800 phone without scrolling', (tester) async {
    // A typical phone: 24dp status bar on top and a 24dp gesture bar below.
    tester.view.padding = const FakeViewPadding(top: 24 * 2.625, bottom: 24 * 2.625);
    addTearDown(tester.view.resetPadding);
    await bootApp(tester, songs: songs, size: const Size(360, 800));
    openNowPlaying(shellNavigatorKey.currentContext!);
    await settle(tester, rounds: 8);
    final scrollables = find.descendant(of: find.byType(NowPlayingScreen), matching: find.byType(Scrollable));
    expect(scrollables, findsWidgets);
    for (final e in scrollables.evaluate()) {
      final state = (e as StatefulElement).state as ScrollableState;
      if (state.axisDirection != AxisDirection.down) continue;
      expect(state.position.maxScrollExtent, 0, reason: 'the player should not need to scroll');
    }
  });

  testWidgets('touch targets are at least 48dp on the main screens', (tester) async {
    await bootApp(tester, songs: songs);
    final ctx = shellNavigatorKey.currentContext!;
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    openNowPlaying(ctx);
    await settle(tester);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  });
}

Future<List<String>> walkAllScreens(
  WidgetTester tester,
  List<Song> songs,
  Size size,
  double scale, {
  AppearanceMode mode = AppearanceMode.dark,
  TextSize textSize = TextSize.standard,
}) async {
  final problems = <String>{};
  var where = 'startup';
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    final first = details.exceptionAsString().split('\n').first;
    final full = details.toString();
    final loc = RegExp(r'lib/[\w/]+\.dart:\d+').firstMatch(full)?.group(0) ?? '';
    problems.add('$where: $first $loc');
  };
  try {
    final app = await bootApp(tester, songs: songs, size: size, textScale: scale, mode: mode, textSize: textSize);
    final c = app.container;
    final index = c.read(libraryIndexProvider);
    BuildContext ctx() => shellNavigatorKey.currentContext!;
    final long = songs[15];

    Future<void> visit(String name, {bool scroll = true}) async {
      where = name;
      await settle(tester, rounds: 3);
      if (scroll) {
        final center = tester.getCenter(find.byType(Scaffold).last);
        await tester.dragFrom(center, const Offset(0, -2500));
        await settle(tester, rounds: 2);
        await tester.dragFrom(center, const Offset(0, -2500));
        await settle(tester, rounds: 2);
      }
    }

    Future<void> back() async {
      Navigator.of(ctx()).maybePop();
      await settle(tester, rounds: 2);
    }

    Future<void> sheet(String name, void Function() open) async {
      where = name;
      open();
      await settle(tester, rounds: 3);
      Navigator.of(ctx(), rootNavigator: true).pop();
      await settle(tester, rounds: 2);
    }

    for (final (i, name) in ['Home', 'Songs', 'Albums', 'Artists', 'Playlists'].indexed) {
      c.read(tabIndexProvider.notifier).set(i);
      await visit('$name tab');
      c.read(tabIndexProvider.notifier).set(i);
      await settle(tester, rounds: 1);
    }
    c.read(tabIndexProvider.notifier).set(0);
    await settle(tester, rounds: 2);

    openAlbum(ctx(), index.albumsById[index.albums.firstWhere((a) => a.title.startsWith('An Extremely')).id]!);
    await visit('Album (long name)');
    await back();
    openArtist(ctx(), index.artistsByName[long.artist]!);
    await visit('Artist (long name)');
    await back();
    openPlaylist(ctx(), 'pl_2');
    await visit('Playlist (long name)');
    await back();
    openFavorites(ctx());
    await visit('Favorites');
    await back();
    openGroups(ctx(), GroupKind.genres);
    await visit('Genres');
    await back();
    openGroups(ctx(), GroupKind.folders);
    await visit('Folders');
    await back();
    openSongList(ctx(), 'Recently added, with a long heading that wraps', songs);
    await visit('Song list');
    await back();
    openStats(ctx());
    await visit('Your listening');
    await back();
    openSettings(ctx());
    await visit('Settings');
    await back();

    openSearch(ctx());
    await visit('Search (empty)', scroll: false);
    await tester.enterText(find.byType(TextField).first, 'a');
    await visit('Search results');
    await back();

    openNowPlaying(ctx());
    await visit('Now Playing (long title)', scroll: false);
    final lyricsButton = find.text('Lyrics');
    if (lyricsButton.evaluate().isNotEmpty) {
      await tester.tap(lyricsButton.last, warnIfMissed: false);
      await visit('Lyrics view', scroll: false);
      await tester.tap(find.text('Lyrics').last, warnIfMissed: false);
      await settle(tester, rounds: 2);
    }
    await sheet('Queue sheet', () => showQueue(ctx()));
    await sheet('Sleep timer sheet', () => showSleepTimer(ctx()));
    await sheet('Speed and volume sheet', () => showPlaybackSheet(ctx()));
    await sheet('Equalizer sheet', () => showEqualizer(ctx()));
    await sheet('Song options sheet', () => showSongOptions(ctx(), long));
    await sheet('Bookmarks sheet', () => showBookmarks(ctx(), long));
    await sheet('Song details sheet', () => showSongDetails(ctx(), long));
    await sheet('Add to playlist sheet', () => showAddToPlaylist(ctx(), [long]));
    Navigator.of(ctx(), rootNavigator: true).maybePop();
    await settle(tester, rounds: 2);
  } finally {
    FlutterError.onError = original;
  }
  final ex = tester.takeException();
  if (ex != null) problems.add('$where: $ex');
  return [for (final p in problems) '[${size.width.round()}x${size.height.round()} @${(scale * 100).round()}%] $p'];
}

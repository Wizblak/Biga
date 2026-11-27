// Screenshots of the trickiest layouts, for a visual check of the responsive pass.
// Run with: flutter test test_screens/responsive_shots_test.dart --update-goldens
import 'package:biga/app.dart';
import 'package:biga/domain/models.dart';
import 'package:biga/state/providers.dart';
import 'package:biga/ui/routes.dart';
import 'package:biga/ui/shell.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../test/support/app_harness.dart';

void main() {
  late List<Song> songs;
  setUpAll(() async {
    mockPlatformChannels();
    await loadAppFonts();
    songs = await seedStorage();
  });

  for (final (name, size, scale) in [
    ('c0-phone', const Size(360, 800), 1.0),
    ('r1-320-200', const Size(320, 568), 2.0),
    ('r2-landscape', const Size(780, 360), 1.0),
    ('r3-tablet', const Size(800, 1280), 1.3),
  ]) {
    testWidgets(name, (tester) async {
      if (name == 'c0-phone') {
        tester.view.padding = const FakeViewPadding(top: 24 * 2.625, bottom: 24 * 2.625);
        addTearDown(tester.view.resetPadding);
      }
      final app = await bootApp(tester, songs: songs, size: size, textScale: scale);
      await expectLater(find.byType(BigaApp), matchesGoldenFile('shots/$name-home.png'));
      app.container.read(tabIndexProvider.notifier).set(2);
      await settle(tester);
      await expectLater(find.byType(BigaApp), matchesGoldenFile('shots/$name-albums.png'));
      openNowPlaying(shellNavigatorKey.currentContext!);
      await settle(tester, rounds: 8);
      await expectLater(find.byType(BigaApp), matchesGoldenFile('shots/$name-player.png'));
    });
  }
}

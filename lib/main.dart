import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'audio/biga_audio_handler.dart';
import 'audio/sound.dart';
import 'core/theme.dart';
import 'data/artwork.dart';
import 'data/media_store.dart';
import 'data/storage.dart';
import 'domain/models.dart';
import 'state/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final ProviderContainer container;
  try {
    await Boxes.open();
    final artwork = ArtworkService();
    final handler = await AudioService.init<BigaAudioHandler>(
      builder: () => BigaAudioHandler(artwork: artwork),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'app.biga.playback',
        androidNotificationChannelName: 'Biga playback',
        androidNotificationChannelDescription: 'Song, artist and playback controls while music plays',
        androidNotificationIcon: 'drawable/ic_stat_biga',
        // Neutral dark tint on older Android; Android 12+ colors the player
        // from the album art itself.
        notificationColor: Color(0xFF1A1714),
        // Small cached covers keep the lock screen fast and light on battery.
        artDownscaleWidth: 512,
        artDownscaleHeight: 512,
        preloadArtwork: true,
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
        fastForwardInterval: Duration(seconds: 10),
        rewindInterval: Duration(seconds: 10),
        // Android Auto: albums as a grid, songs as a list, voice search on.
        androidBrowsableRootExtras: {
          'android.media.browse.CONTENT_STYLE_SUPPORTED': true,
          'android.media.browse.CONTENT_STYLE_BROWSABLE_HINT': 2,
          'android.media.browse.CONTENT_STYLE_PLAYABLE_HINT': 1,
          'android.media.browse.SEARCH_SUPPORTED': true,
        },
      ),
    );
    container = ProviderContainer(
      overrides: [audioHandlerProvider.overrideWithValue(handler), artworkServiceProvider.overrideWithValue(artwork)],
    );
    handler.onSongStarted = (song) => container.read(collectionsProvider.notifier).recordPlay(song.id);
    handler.browseIndex = () => container.read(libraryIndexProvider);
    handler.browseCollections = () => container.read(collectionsProvider);
    handler.loudnessOf = measureLoudness;
    handler.resumePositionOf = (song) =>
        container.read(settingsProvider).resumeLongTracks ? ResumeStore.positionFor(song) : null;

    final session = SessionStore(handler);
    await session.restore(container.read(libraryIndexProvider));
    session.start();
    unawaited(applySound(handler, container.read(settingsProvider)));
  } catch (e) {
    runApp(const _StartupError());
    return;
  }

  runApp(UncontrolledProviderScope(container: container, child: const BigaApp()));
}

/// Measures a song once and caches the result, so normalization costs one
/// short decode per song, ever.
Future<double?> measureLoudness(Song song) async {
  final box = Boxes.get(Boxes.loudness);
  final cached = box.get(song.id);
  if (cached is num) return cached.toDouble();
  if (cached == false) return null; // measured before and failed
  final db = await const MediaStoreBridge().loudness(song.uri);
  await box.put(song.id, db ?? false);
  return db;
}

class _StartupError extends StatelessWidget {
  const _StartupError();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildBigaTheme(accent: BigaColors.rose, amoled: false, textScale: 1),
      home: const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(40),
            child: Text(
              'Biga could not open its audio service or local storage. Close the app, check available storage, and try again.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

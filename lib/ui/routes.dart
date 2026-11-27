import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';
import '../domain/models.dart';
import 'screens/album_detail.dart';
import 'screens/artist_detail.dart';
import 'screens/now_playing.dart';
import 'screens/playlist_detail.dart';
import 'screens/search.dart';
import 'screens/settings.dart';
import 'screens/group_list_page.dart';
import 'screens/song_list_page.dart';
import 'screens/stats.dart';

/// Forward pages: fade + small rise, scaled by the motion setting.
Route<T> bigaRoute<T>(BuildContext context, Widget page) {
  final d = Motion.d(context, 420);
  return PageRouteBuilder<T>(
    transitionDuration: d,
    reverseTransitionDuration: Motion.d(context, 320),
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (context, anim, secondary, child) {
      final curved = CurvedAnimation(parent: anim, curve: BigaCurves.emphasized, reverseCurve: Curves.easeInCubic);
      final out = CurvedAnimation(parent: secondary, curve: BigaCurves.standard);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(curved),
          child: FadeTransition(
            opacity: Tween(begin: 1.0, end: 0.6).animate(out),
            child: child,
          ),
        ),
      );
    },
  );
}

/// The player rises from the mini player like a sheet.
Route<void> nowPlayingRoute(BuildContext context) {
  return PageRouteBuilder<void>(
    opaque: false,
    transitionDuration: Motion.d(context, 520),
    reverseTransitionDuration: Motion.d(context, 380),
    pageBuilder: (_, _, _) => const NowPlayingScreen(),
    transitionsBuilder: (context, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: BigaCurves.emphasized, reverseCurve: Curves.easeInCubic);
      return FadeTransition(
        opacity: Tween(begin: 0.0, end: 1.0).animate(
            CurvedAnimation(parent: anim, curve: const Interval(0, 0.6), reverseCurve: const Interval(0.3, 1))),
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.22), end: Offset.zero).animate(curved),
          child: child,
        ),
      );
    },
  );
}

void openNowPlaying(BuildContext context) => Navigator.of(context, rootNavigator: true).push(nowPlayingRoute(context));

void openAlbum(BuildContext context, Album album) =>
    Navigator.of(context).push(bigaRoute(context, AlbumDetailScreen(albumId: album.id)));

void openArtist(BuildContext context, Artist artist) =>
    Navigator.of(context).push(bigaRoute(context, ArtistDetailScreen(name: artist.name)));

void openPlaylist(BuildContext context, String playlistId) =>
    Navigator.of(context).push(bigaRoute(context, PlaylistDetailScreen(playlistId: playlistId)));

void openFavorites(BuildContext context) =>
    Navigator.of(context).push(bigaRoute(context, const PlaylistDetailScreen(playlistId: kFavoritesId)));

void openSearch(BuildContext context) =>
    Navigator.of(context).push(bigaRoute(context, const SearchScreen()));

void openSettings(BuildContext context) =>
    Navigator.of(context).push(bigaRoute(context, const SettingsScreen()));

void openSongList(BuildContext context, String title, List<Song> songs) =>
    Navigator.of(context).push(bigaRoute(context, SongListPage(title: title, songs: songs)));

void openGroups(BuildContext context, GroupKind kind) =>
    Navigator.of(context).push(bigaRoute(context, GroupListPage(kind: kind)));

void openStats(BuildContext context) => Navigator.of(context).push(bigaRoute(context, const StatsScreen()));

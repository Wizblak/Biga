import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../state/providers.dart';
import '../shell.dart';
import '../sheets.dart';
import '../widgets/artwork.dart';
import '../widgets/collection_header.dart';
import '../widgets/common.dart';
import '../widgets/pressable.dart';
import '../widgets/song_tile.dart';

class AlbumDetailScreen extends ConsumerWidget {
  const AlbumDetailScreen({super.key, required this.albumId});
  final String albumId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final album = ref.watch(libraryIndexProvider.select((i) => i.albumsById[albumId]));
    final hasSong = ref.watch(currentSongProvider.select((s) => s != null));
    if (album == null) {
      return const Scaffold(
        body: Column(
          children: [
            BigaBackBar(),
            Expanded(
              child: EmptyState(
                title: 'This album has been removed.',
                message: 'Return to your collection to choose another album.',
              ),
            ),
          ],
        ),
      );
    }
    final handler = ref.read(audioHandlerProvider);
    final width = MediaQuery.sizeOf(context).width;
    final yearText = album.year > 0 ? '${album.year}  ·  ' : '';
    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: BigaBackBar(
              actions: [
                BigaIconButton(
                  icon: Icons.more_horiz_rounded,
                  tooltip: 'Album options',
                  onPressed: () => _albumOptions(context, ref),
                ),
              ],
            ),
          ),
          SliverToBoxAdapter(
            child: CollectionHeader(
              art: Artwork(song: album.cover, size: width * 0.66, radius: 32, iconScale: 0.2),
              title: album.title,
              subtitle: album.artist,
              detail: '$yearText${plural(album.songs.length, 'song')}  ·  ${formatLongDuration(album.totalDuration)}',
            ),
          ),
          SliverToBoxAdapter(child: PlayShuffleRow(songs: album.songs)),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
          SliverFixedExtentList(
            itemExtent: songTileHeight(context),
            delegate: SliverChildBuilderDelegate(
              (context, i) => SongTile(
                song: album.songs[i],
                showArt: false,
                leadingNumber: i + 1,
                onTap: () => handler.playSongs(album.songs, index: i),
              ),
              childCount: album.songs.length,
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(height: shellBottomPadding(context, hasSong: hasSong)),
          ),
        ],
      ),
    );
  }

  void _albumOptions(BuildContext context, WidgetRef ref) {
    final album = ref.read(libraryIndexProvider).albumsById[albumId];
    if (album == null) return;
    final handler = ref.read(audioHandlerProvider);
    showBigaSheet(
      context,
      (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetAction(
              icon: Icons.playlist_play_rounded,
              label: 'Play next',
              onTap: () {
                Navigator.of(ctx).pop();
                handler.playNext(album.songs);
              },
            ),
            SheetAction(
              icon: Icons.queue_music_rounded,
              label: 'Add to queue',
              onTap: () {
                Navigator.of(ctx).pop();
                handler.addToQueue(album.songs);
                showBigaSnack(context, 'Added to queue');
              },
            ),
            SheetAction(
              icon: Icons.playlist_add_rounded,
              label: 'Add to a playlist',
              onTap: () {
                Navigator.of(ctx).pop();
                showAddToPlaylist(context, album.songs);
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../sheets.dart';
import '../shell.dart';
import '../widgets/artwork.dart';
import '../widgets/collection_header.dart';
import '../widgets/common.dart';
import '../widgets/pressable.dart';
import '../widgets/song_tile.dart';

const kFavoritesId = '__favorites__';

/// Favorites and user playlists. Rows can be dragged to reorder and swiped
/// away to remove.
class PlaylistDetailScreen extends ConsumerWidget {
  const PlaylistDetailScreen({super.key, required this.playlistId});
  final String playlistId;

  bool get isFavorites => playlistId == kFavoritesId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(collectionsProvider);
    final index = ref.watch(libraryIndexProvider);
    final hasSong = ref.watch(currentSongProvider.select((s) => s != null));
    final Playlist? playlist = isFavorites ? null : c.playlists.where((p) => p.id == playlistId).firstOrNull;
    if (!isFavorites && playlist == null) {
      return const Scaffold(
        body: Column(
          children: [
            BigaBackBar(),
            Expanded(
              child: EmptyState(title: 'Not available', message: 'This playlist was deleted.'),
            ),
          ],
        ),
      );
    }
    final ids = isFavorites ? c.favorites : playlist!.songIds;
    final songs = index.resolve(ids);
    final name = isFavorites ? 'Favorites' : playlist!.name;
    final handler = ref.read(audioHandlerProvider);
    final notifier = ref.read(collectionsProvider.notifier);
    final width = MediaQuery.sizeOf(context).width;
    final total = songs.fold(Duration.zero, (d, s) => d + s.duration);

    void reorder(int from, int to) {
      final list = [...songs.map((s) => s.id)];
      final id = list.removeAt(from);
      list.insert(to, id);
      if (isFavorites) {
        notifier.replace(c.copyWith(favorites: list));
      } else {
        notifier.setPlaylistSongs(playlistId, list);
      }
    }

    void remove(Song s) {
      if (isFavorites) {
        notifier.toggleFavorite(s.id);
      } else {
        notifier.setPlaylistSongs(playlistId, [
          for (final x in playlist!.songIds)
            if (x != s.id) x,
        ]);
      }
    }

    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: BigaBackBar(
              actions: [
                if (!isFavorites)
                  BigaIconButton(
                    icon: Icons.more_horiz_rounded,
                    tooltip: 'Playlist options',
                    onPressed: () => _options(context, ref, playlist!),
                  ),
              ],
            ),
          ),
          SliverToBoxAdapter(
            child: CollectionHeader(
              art: songs.isEmpty
                  ? Consumer(
                      builder: (context, ref, _) {
                        final accent = ref.watch(accentProvider);
                        return Container(
                          width: width * 0.56,
                          height: width * 0.56,
                          decoration: BoxDecoration(
                            color: accentTint(accent, Theme.of(context).scaffoldBackgroundColor),
                            borderRadius: BorderRadius.circular(32),
                          ),
                          child: Icon(
                            isFavorites ? Icons.favorite_rounded : Icons.queue_music_rounded,
                            color: accent,
                            size: 72,
                          ),
                        );
                      },
                    )
                  : Artwork(song: songs.first, size: width * 0.56, radius: 32, iconScale: 0.2),
              title: name,
              subtitle: isFavorites ? 'All your favorites' : 'Your playlist',
              detail: songs.isEmpty ? null : '${plural(songs.length, 'song')}  ·  ${formatLongDuration(total)}',
            ),
          ),
          if (songs.isEmpty)
            SliverToBoxAdapter(
              child: EmptyState(
                icon: isFavorites ? Icons.favorite_border_rounded : Icons.playlist_add_rounded,
                title: isFavorites ? 'Keep the ones you love.' : 'Your playlist is empty.',
                message: isFavorites
                    ? 'Tap a heart while listening to save the songs that stay with you.'
                    : "Open a song's menu to add it to a playlist, or tap its heart to save it.",
              ),
            )
          else ...[
            SliverToBoxAdapter(child: PlayShuffleRow(songs: songs)),
            const SliverToBoxAdapter(child: SizedBox(height: 16)),
            SliverReorderableList(
              itemCount: songs.length,
              onReorderItem: reorder,
              proxyDecorator: (child, _, anim) => AnimatedBuilder(
                animation: anim,
                builder: (context, child) => Material(
                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                  elevation: 12 * anim.value,
                  borderRadius: BorderRadius.circular(18),
                  child: child,
                ),
                child: child,
              ),
              itemBuilder: (context, i) {
                final s = songs[i];
                return Dismissible(
                  key: ValueKey('pl-${s.id}'),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 28),
                    color: BigaColors.danger.withValues(alpha: 0.16),
                    child: Icon(Icons.delete_outline_rounded, color: BigaColors.danger),
                  ),
                  onDismissed: (_) {
                    remove(s);
                    showBigaSnack(context, isFavorites ? 'Removed from favorites' : 'Removed from $name');
                  },
                  child: SongTile(
                    song: s,
                    onTap: () => handler.playSongs(songs, index: i),
                    trailing: ReorderableDragStartListener(
                      index: i,
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: Icon(Icons.drag_handle_rounded, color: BigaColors.textMuted),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
          SliverToBoxAdapter(
            child: SizedBox(height: shellBottomPadding(context, hasSong: hasSong)),
          ),
        ],
      ),
    );
  }

  void _options(BuildContext context, WidgetRef ref, Playlist p) {
    final notifier = ref.read(collectionsProvider.notifier);
    showBigaSheet(
      context,
      (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetAction(
              icon: Icons.edit_rounded,
              label: 'Rename playlist',
              onTap: () async {
                Navigator.of(ctx).pop();
                final name = await promptText(context, title: 'Rename playlist', initial: p.name);
                if (name != null && name.trim().isNotEmpty) notifier.renamePlaylist(p.id, name);
              },
            ),
            SheetAction(
              icon: Icons.delete_outline_rounded,
              label: 'Delete playlist',
              color: BigaColors.danger,
              onTap: () async {
                Navigator.of(ctx).pop();
                final ok = await confirmDialog(
                  context,
                  title: 'Delete playlist?',
                  message: '"${p.name}" will be deleted. Your songs stay in your library.',
                  confirm: 'Delete',
                );
                if (ok) {
                  notifier.deletePlaylist(p.id);
                  if (context.mounted) Navigator.of(context).maybePop();
                }
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

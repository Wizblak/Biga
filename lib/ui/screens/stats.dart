import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../domain/stats.dart';
import '../../state/providers.dart';
import '../routes.dart';
import '../shell.dart';
import '../widgets/artwork.dart';
import '../widgets/common.dart';
import '../widgets/pressable.dart';
import '../widgets/song_tile.dart';

/// "Your listening": play counts turned into something worth looking at.
class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(libraryIndexProvider);
    final c = ref.watch(collectionsProvider);
    final stats = ListeningStats.from(index, c);
    final hasSong = ref.watch(currentSongProvider.select((s) => s != null));
    final accent = ref.watch(accentProvider);
    final handler = ref.read(audioHandlerProvider);
    final tt = Theme.of(context).textTheme;
    final surface = Theme.of(context).colorScheme.surfaceContainer;

    Widget tile(String value, String label) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(22)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: tt.headlineSmall!.copyWith(color: accent),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(label, style: tt.bodyMedium),
          ],
        ),
      ),
    );

    Widget rankRow(String title, String subtitle, int plays, VoidCallback? onTap, {Widget? leading}) => Pressable(
      onTap: onTap ?? () {},
      scale: 0.985,
      semanticLabel: title,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: BigaSpace.gutter, vertical: 10),
        child: Row(
          children: [
            ?leading,
            if (leading != null) const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.titleMedium),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodyMedium),
                  ],
                ],
              ),
            ),
            Text(plural(plays, 'play'), style: tt.bodyMedium!.copyWith(color: accent)),
          ],
        ),
      ),
    );

    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          const SliverToBoxAdapter(child: BigaBackBar()),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(BigaSpace.gutter, 8, BigaSpace.gutter, 6),
              child: Text('Your listening', style: tt.displaySmall),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(BigaSpace.gutter, 0, BigaSpace.gutter, 20),
              child: Text(
                'Counted on this phone. Nothing leaves it.',
                style: tt.bodyLarge!.copyWith(color: BigaColors.textMuted),
              ),
            ),
          ),
          if (stats.totalPlays == 0)
            const SliverToBoxAdapter(
              child: EmptyState(
                icon: Icons.insights_rounded,
                title: 'Press play to begin.',
                message: 'Your most played songs, artists and genres will show up here.',
              ),
            )
          else ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: BigaSpace.gutter),
                child: Column(
                  children: [
                    Row(
                      children: [
                        tile('${stats.totalPlays}', 'Plays'),
                        const SizedBox(width: 12),
                        tile(formatLongDuration(stats.timeListened), 'Listened (about)'),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        tile('${stats.songsPlayed}', 'Songs played'),
                        const SizedBox(width: 12),
                        tile('${c.favorites.length}', 'Favorites'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            const SliverToBoxAdapter(child: SectionHeader(title: 'Top songs')),
            SliverList.builder(
              itemCount: stats.topSongs.length,
              itemBuilder: (context, i) {
                final r = stats.topSongs[i];
                return SongTile(
                  song: r.item,
                  leadingNumber: i + 1,
                  showArt: false,
                  subtitle: '${r.item.artist}  ·  ${plural(r.plays, 'play')}',
                  onTap: () => handler.playSongs([for (final x in stats.topSongs) x.item], index: i),
                );
              },
            ),
            if (stats.topArtists.isNotEmpty) ...[
              const SliverToBoxAdapter(child: SectionHeader(title: 'Top artists')),
              SliverList.list(
                children: [
                  for (final r in stats.topArtists)
                    rankRow(r.item, '', r.plays, () {
                      final a = index.artistsByName[r.item];
                      if (a != null) openArtist(context, a);
                    }),
                ],
              ),
            ],
            if (stats.topAlbums.isNotEmpty) ...[
              const SliverToBoxAdapter(child: SectionHeader(title: 'Top albums')),
              SliverList.list(
                children: [
                  for (final r in stats.topAlbums)
                    rankRow(
                      r.item.title,
                      r.item.artist,
                      r.plays,
                      () => openAlbum(context, r.item),
                      leading: Artwork(song: r.item.songs.first, size: 48, radius: 12, iconScale: 0.4),
                    ),
                ],
              ),
            ],
            if (stats.topGenres.isNotEmpty) ...[
              const SliverToBoxAdapter(child: SectionHeader(title: 'Top genres')),
              SliverList.list(children: [for (final r in stats.topGenres) rankRow(r.item, '', r.plays, null)]),
            ],
          ],
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(BigaSpace.gutter, 28, BigaSpace.gutter, 0),
              child: Text(
                'Your library: ${plural(index.songs.length, 'song')}, ${plural(index.albums.length, 'album')}, '
                '${plural(index.artists.length, 'artist')}, ${formatLongDuration(stats.libraryLength)} of music.',
                style: tt.bodyMedium,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(height: shellBottomPadding(context, hasSong: hasSong)),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';
import '../shell.dart';
import '../widgets/artwork.dart';
import '../widgets/collection_header.dart';
import '../widgets/common.dart';
import '../widgets/song_tile.dart';
import 'albums.dart';

class ArtistDetailScreen extends ConsumerWidget {
  const ArtistDetailScreen({super.key, required this.name});
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artist = ref.watch(libraryIndexProvider.select((i) => i.artistsByName[name]));
    final hasSong = ref.watch(currentSongProvider.select((s) => s != null));
    if (artist == null) {
      return const Scaffold(
        body: Column(
          children: [
            BigaBackBar(),
            Expanded(
              child: EmptyState(title: 'Not available', message: 'These tracks are no longer in your library.'),
            ),
          ],
        ),
      );
    }
    final handler = ref.read(audioHandlerProvider);
    final width = MediaQuery.sizeOf(context).width;
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          const SliverToBoxAdapter(child: BigaBackBar()),
          SliverToBoxAdapter(
            child: CollectionHeader(
              art: Artwork(song: artist.cover, size: width * 0.52, radius: width * 0.26, iconScale: 0.24),
              title: artist.name,
              subtitle: 'Artist collection',
              detail: '${plural(artist.albums.length, 'album')}  ·  ${plural(artist.songs.length, 'song')}',
            ),
          ),
          SliverToBoxAdapter(child: PlayShuffleRow(songs: artist.songs)),
          if (artist.albums.length > 1) ...[
            const SliverToBoxAdapter(child: SectionHeader(title: 'Albums')),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 236,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: BigaSpace.gutter),
                  itemCount: artist.albums.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 16),
                  itemBuilder: (context, i) => SizedBox(width: 160, child: AlbumCard(album: artist.albums[i])),
                ),
              ),
            ),
          ],
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(BigaSpace.gutter, 28, BigaSpace.gutter, 8),
              child: Text('Songs', style: tt.headlineMedium),
            ),
          ),
          SliverFixedExtentList(
            itemExtent: songTileHeight(context),
            delegate: SliverChildBuilderDelegate(
              (context, i) => SongTile(
                song: artist.songs[i],
                subtitle: artist.songs[i].album,
                onTap: () => handler.playSongs(artist.songs, index: i),
              ),
              childCount: artist.songs.length,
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

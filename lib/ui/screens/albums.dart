import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../library_actions.dart';
import '../routes.dart';
import '../shell.dart';
import '../widgets/artwork.dart';
import '../widgets/common.dart';
import '../widgets/pressable.dart';
import 'songs.dart';

class AlbumsScreen extends ConsumerWidget {
  const AlbumsScreen({super.key, required this.controller});
  final ScrollController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final albums = ref.watch(libraryIndexProvider).albums;
    final hasSong = ref.watch(currentSongProvider.select((s) => s != null));
    return CustomScrollView(
      controller: controller,
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        SliverToBoxAdapter(
          child: TabTitle(title: 'Albums', subtitle: albums.isEmpty ? null : plural(albums.length, 'album')),
        ),
        if (albums.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.album_rounded,
              title: 'A home for every album.',
              message: 'Scan or import music to see your albums here.',
              actions: [
                FilledButton(onPressed: () => requestAccessAndScan(context, ref), child: const Text('Scan my music')),
              ],
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: BigaSpace.gutter),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                mainAxisSpacing: 24,
                crossAxisSpacing: 16,
                childAspectRatio: 0.74,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, i) => AlbumCard(album: albums[i]),
                childCount: albums.length,
              ),
            ),
          ),
        SliverToBoxAdapter(child: SizedBox(height: shellBottomPadding(context, hasSong: hasSong))),
      ],
    );
  }
}

class AlbumCard extends StatelessWidget {
  const AlbumCard({super.key, required this.album});
  final Album album;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Pressable(
      onTap: () => openAlbum(context, album),
      semanticLabel: '${album.title} by ${album.artist}',
      child: LayoutBuilder(builder: (context, c) {
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(BigaRadii.card),
              boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 18, offset: Offset(0, 10))],
            ),
            child: Artwork(song: album.cover, size: c.maxWidth, radius: BigaRadii.card),
          ),
          const SizedBox(height: 12),
          Text(album.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.titleMedium),
          const SizedBox(height: 3),
          Text(album.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodyMedium),
        ]);
      }),
    );
  }
}

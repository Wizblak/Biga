import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../shell.dart';
import '../widgets/collection_header.dart';
import '../widgets/common.dart';
import '../widgets/song_tile.dart';

/// "View all" destination for any home section.
class SongListPage extends ConsumerWidget {
  const SongListPage({super.key, required this.title, required this.songs});
  final String title;
  final List<Song> songs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final handler = ref.read(audioHandlerProvider);
    final hasSong = ref.watch(currentSongProvider.select((s) => s != null));
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          const SliverToBoxAdapter(child: BigaBackBar()),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(BigaSpace.gutter, 8, BigaSpace.gutter, 6),
              child: Text(title, style: tt.displaySmall),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(BigaSpace.gutter, 0, BigaSpace.gutter, 24),
              child: Text(plural(songs.length, 'song'), style: tt.bodyLarge!.copyWith(color: BigaColors.textMuted)),
            ),
          ),
          SliverToBoxAdapter(child: PlayShuffleRow(songs: songs)),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
          SliverFixedExtentList(
            itemExtent: songTileHeight(context),
            delegate: SliverChildBuilderDelegate(
              (context, i) => SongTile(
                song: songs[i],
                onTap: () => handler.playSongs(songs, index: i),
              ),
              childCount: songs.length,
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
